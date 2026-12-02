#include "matmul_dispatch_internal.hpp"
#include "matmul.hpp"

#include <algorithm>
#include <cstring>
#include <limits>

#ifdef MINI_GPU_DISPATCH_HAS_SSE
#include "register_experiment.hpp"
#endif
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
#include <cpuid.h>
#endif
#ifdef __linux__
#include <sys/utsname.h>
#endif

#ifndef MINI_GPU_MATMUL_PLATFORM
#define MINI_GPU_MATMUL_PLATFORM "unknown"
#endif
#ifndef MINI_GPU_MATMUL_BUILD
#define MINI_GPU_MATMUL_BUILD "unknown"
#endif

namespace mini_gpu {
namespace {

dispatch::Capabilities detect_capabilities() {
    dispatch::Capabilities capabilities;
    capabilities.profile.platform = MINI_GPU_MATMUL_PLATFORM;
    capabilities.profile.build = MINI_GPU_MATMUL_BUILD;
#ifdef __linux__
    utsname system{};
    if (uname(&system) == 0 && std::string_view(system.release).find("WSL2")
                                   != std::string_view::npos) {
        capabilities.profile.platform = MINI_GPU_MATMUL_PLATFORM "-WSL2";
    }
#endif
#ifdef MINI_GPU_DISPATCH_HAS_SSE
    capabilities.sse4x16_built = true;
#endif
#if defined(__x86_64__) && (defined(__GNUC__) || defined(__clang__))
    unsigned eax, ebx, ecx, edx;
    if (__get_cpuid(0, &eax, &ebx, &ecx, &edx)) {
        static char vendor[13]{};
        std::memcpy(vendor, &ebx, 4);
        std::memcpy(vendor + 4, &edx, 4);
        std::memcpy(vendor + 8, &ecx, 4);
        capabilities.profile.cpu_vendor = vendor;
    }
    if (__get_cpuid(1, &eax, &ebx, &ecx, &edx)) {
        capabilities.profile.cpu_signature = eax;
        capabilities.sse_available = (edx & bit_SSE) != 0;
    }
#endif
    return capabilities;
}

bool checked_elements(std::size_t rows, std::size_t columns, std::size_t& count) {
    // Bound the span by both the byte size and the pointer difference range.
    constexpr auto max_bytes = std::min<std::size_t>(
        std::numeric_limits<std::size_t>::max(),
        std::numeric_limits<std::ptrdiff_t>::max()
    );
    constexpr auto max_elements = max_bytes / sizeof(float);
    if (rows != 0 && columns > max_elements / rows) {
        return false;
    }
    count = rows * columns;
    return true;
}

struct MatmulPlan {
    MatmulStatus status;
    MatmulPath path = MatmulPath::None;
    std::size_t output_elements = 0;
};

MatmulPlan validate(const MatmulDesc& desc, const MatmulOperands& operands) {
    if (desc.layout != MatmulLayout::RowMajor) {
        return {MatmulStatus::UnsupportedLayout};
    }
    if (desc.numerical_policy != NumericalPolicy::Strict
        && desc.numerical_policy != NumericalPolicy::AllowReassociation) {
        return {MatmulStatus::UnsupportedNumericalPolicy};
    }

    const auto m = desc.m;
    const auto n = desc.n;
    const auto k = desc.k;
    // An empty output has no addressed elements, even for large input dimensions.
    if (m == 0 || n == 0) {
        return {MatmulStatus::Success, MatmulPath::EmptyOutput};
    }

    // Check count and byte span before comparing capacity or doing pointer arithmetic.
    std::size_t c_elements = 0;
    if (!checked_elements(m, n, c_elements)) {
        return {MatmulStatus::SizeOverflow};
    }
    // An empty dot product has an output element to write, but reads no inputs.
    if (k == 0) {
        if (!operands.c.data) {
            return {MatmulStatus::NullBuffer};
        }
        if (operands.c.elements < c_elements) {
            return {MatmulStatus::InsufficientCapacity};
        }
        return {MatmulStatus::Success, MatmulPath::ZeroOutput, c_elements};
    }

    std::size_t a_elements = 0;
    std::size_t b_elements = 0;
    if (!checked_elements(m, k, a_elements) || !checked_elements(k, n, b_elements)) {
        return {MatmulStatus::SizeOverflow};
    }
    if (!operands.a.data || !operands.b.data || !operands.c.data) {
        return {MatmulStatus::NullBuffer};
    }
    if (operands.a.elements < a_elements || operands.b.elements < b_elements
        || operands.c.elements < c_elements) {
        return {MatmulStatus::InsufficientCapacity};
    }
    return {MatmulStatus::Success, MatmulPath::StrictIkj};
}

void execute(const MatmulPlan& plan, const MatmulDesc& desc, const MatmulOperands& operands) {
    switch (plan.path) {
    case MatmulPath::None:
    case MatmulPath::EmptyOutput:
        return;
    case MatmulPath::ZeroOutput:
        std::fill_n(operands.c.data, plan.output_elements, 0.0F);
        return;
    case MatmulPath::StrictSse4x16:
#ifdef MINI_GPU_DISPATCH_HAS_SSE
        matmul_cpu_register_blocked_ikj(
            operands.a.data, operands.b.data, operands.c.data,
            desc.m, desc.n, desc.k, 128, 128, 128, RegisterTile::r4c16
        );
        return;
#else
        [[fallthrough]];
#endif
    case MatmulPath::StrictIkj:
        matmul_cpu_ikj(operands.a.data, operands.b.data, operands.c.data,
                       desc.m, desc.n, desc.k);
        return;
    }
}

}  // namespace

namespace dispatch {

const Capabilities& host_capabilities() {
    static const auto capabilities = detect_capabilities();
    return capabilities;
}

Selection select(const MatmulDesc& desc, const Capabilities& capabilities, const RuleSet* rules) {
    // Report the first failed gate. Build and ISA checks establish executability.
    if (!capabilities.sse4x16_built) {
        return {MatmulPath::StrictIkj, MatmulFallback::KernelNotBuilt};
    }
    if (!capabilities.sse_available) {
        return {MatmulPath::StrictIkj, MatmulFallback::IsaUnavailable};
    }
    // No rule set and an uncovered shape both report NoMatchingRule.
    if (!rules) {
        return {MatmulPath::StrictIkj, MatmulFallback::NoMatchingRule};
    }

    // Shape predicates are only applicable to the profile they were written for.
    const auto& host = capabilities.profile;
    const auto& expected = rules->profile;
    if (host.platform != expected.platform || host.build != expected.build
        || host.cpu_vendor != expected.cpu_vendor || host.cpu_signature != expected.cpu_signature) {
        return {MatmulPath::StrictIkj, MatmulFallback::ProfileMismatch};
    }
    const auto rule_id = rules->match ? rules->match(desc) : std::string_view{};
    if (rule_id.empty()) {
        return {MatmulPath::StrictIkj, MatmulFallback::NoMatchingRule};
    }
    return {MatmulPath::StrictSse4x16, MatmulFallback::None, rule_id};
}

MatmulStatus run_with_rules(
    const MatmulDesc& desc, const MatmulOperands& operands, const RuleSet* rules,
    MatmulTrace* trace
) {
    using Clock = std::chrono::steady_clock;
    using Nanoseconds = std::chrono::nanoseconds;
    const auto start = trace ? Clock::now() : Clock::time_point{};
    auto plan = validate(desc, operands);
    const auto validated = trace ? Clock::now() : Clock::time_point{};
    if (trace) {
        *trace = {};
    }

    // Probe capabilities only for nontrivial calls that request rules or diagnostics.
    if (plan.path == MatmulPath::StrictIkj && (rules || trace)) {
        const auto selection_start = trace ? Clock::now() : Clock::time_point{};
        const auto& capabilities = host_capabilities();
        const auto selection = select(desc, capabilities, rules);
        plan.path = selection.path;
        if (trace) {
            trace->selection_time = std::chrono::duration_cast<Nanoseconds>(Clock::now() - selection_start);
            trace->profile = capabilities.profile;
            trace->sse4x16_built = capabilities.sse4x16_built;
            trace->sse_available = capabilities.sse_available;
            trace->fallback = selection.fallback;
            trace->rule_id = selection.rule_id;
        }
    }

    const auto execute_start = trace ? Clock::now() : Clock::time_point{};
    execute(plan, desc, operands);
    if (trace) {
        const auto finished = Clock::now();
        trace->path = plan.path;
        trace->validation_time = std::chrono::duration_cast<Nanoseconds>(validated - start);
        if (plan.path != MatmulPath::None && plan.path != MatmulPath::EmptyOutput) {
            trace->execution_time = std::chrono::duration_cast<Nanoseconds>(finished - execute_start);
        }
        trace->total_time = std::chrono::duration_cast<Nanoseconds>(Clock::now() - start);
    }

    return plan.status;
}

}  // namespace dispatch

// Production passes no rules. Candidate rules are injected by tests and benchmarks.
MatmulStatus matmul(const MatmulDesc& desc, const MatmulOperands& operands) {
    return dispatch::run_with_rules(desc, operands, nullptr);
}

MatmulStatus matmul_diagnose(
    const MatmulDesc& desc, const MatmulOperands& operands, MatmulTrace& trace
) {
    return dispatch::run_with_rules(desc, operands, nullptr, &trace);
}

}  // namespace mini_gpu
