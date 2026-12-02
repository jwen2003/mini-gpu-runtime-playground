#include "matmul_dispatch.hpp"
#include "matmul.hpp"
#include "matmul_dispatch_internal.hpp"
#include "cancellation_cases.hpp"
#include "numerics_metrics.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <iostream>
#include <limits>
#include <random>
#include <stdexcept>
#include <vector>

namespace {

using namespace mini_gpu;

void expect(bool condition, const char* message) {
    if (!condition) {
        throw std::runtime_error(message);
    }
}

void expect_valid_timing(const MatmulTrace& trace) {
    const auto zero = std::chrono::nanoseconds::zero();
    expect(trace.validation_time >= zero && trace.selection_time >= zero
               && trace.execution_time >= zero,
           "phase durations are nonnegative");
    expect(trace.total_time >= trace.validation_time + trace.selection_time + trace.execution_time,
           "total duration includes measured phases");
}

void test_known_rectangular_product() {
    const std::array<float, 6> a{1, 2, 3, 4, 5, 6};
    const std::array<float, 6> b{7, 8, 9, 10, 11, 12};
    std::array<float, 5> c{-1, -1, -1, -1, 99};
    const std::array<float, 5> expected{58, 64, 139, 154, 99};
    const MatmulOperands operands{{a.data(), a.size()}, {b.data(), b.size()},
                                  {c.data(), c.size()}};

    expect(matmul({2, 2, 3}, operands) == MatmulStatus::Success, "strict status");
    expect(c == expected, "strict result and output bounds");
    c = {-2, -2, -2, -2, 99};

    MatmulTrace trace;
    const MatmulDesc relaxed{2, 2, 3, MatmulLayout::RowMajor,
                             NumericalPolicy::AllowReassociation};
    expect(matmul_diagnose(relaxed, operands, trace) == MatmulStatus::Success,
           "relaxed policy can use strict baseline");
    expect(trace.path == MatmulPath::StrictIkj, "strict baseline diagnosis");
#ifdef MINI_GPU_EXPECT_DISPATCH_SSE
    expect(trace.sse4x16_built && trace.sse_available, "SSE build and host capability");
    expect(trace.fallback == MatmulFallback::NoMatchingRule, "uncalibrated build fallback");
#else
    expect(!trace.sse4x16_built && trace.fallback == MatmulFallback::KernelNotBuilt,
           "baseline-only build fallback");
#endif
    expect(trace.rule_id.empty() && !trace.profile.build.empty(), "baseline trace identity");
    expect_valid_timing(trace);
    expect(c == expected, "diagnostic result and overwrite semantics");
}

void test_empty_dimensions() {
    const auto huge = std::numeric_limits<std::size_t>::max();
    MatmulTrace trace;
    expect(matmul({0, huge, huge}, {}) == MatmulStatus::Success, "empty M");
    expect(matmul_diagnose({huge, 0, huge}, {}, trace) == MatmulStatus::Success,
           "empty N");
    expect(trace.path == MatmulPath::EmptyOutput, "empty output diagnosis");
    expect(trace.fallback == MatmulFallback::None && trace.profile.build.empty(),
           "empty output bypasses dispatch");
    expect(trace.execution_time == std::chrono::nanoseconds::zero(),
           "empty output has no execution time");
    expect_valid_timing(trace);

    std::array<float, 5> c{-0.0F, -1, 2, 3, 99};
    const MatmulOperands operands{{}, {}, {c.data(), c.size()}};
    expect(matmul_diagnose({2, 2, 0}, operands, trace) == MatmulStatus::Success,
           "zero K with null inputs");
    expect(trace.path == MatmulPath::ZeroOutput, "zero K diagnosis");
    expect_valid_timing(trace);
    for (std::size_t index = 0; index < 4; ++index) {
        expect(c[index] == 0.0F && !std::signbit(c[index]), "zero K writes positive zero");
    }
    expect(c.back() == 99, "zero K preserves output padding");
    expect(matmul({2, 2, 0}, {}) == MatmulStatus::NullBuffer, "zero K requires C");
}

void test_rejected_calls_preserve_output() {
    float a = 2;
    float b = 3;
    float c = 99;
    const MatmulOperands operands{{&a, 1}, {&b, 1}, {&c, 1}};
    const MatmulDesc desc{1, 1, 1};

    const auto check = [&](const MatmulDesc& request, const MatmulOperands& buffers,
                           MatmulStatus expected, const char* name) {
        MatmulTrace trace;
        trace.path = MatmulPath::StrictIkj;
        trace.execution_time = std::chrono::nanoseconds(1);
        expect(matmul(request, buffers) == expected, name);
        expect(c == 99, "rejected plain call preserves C");
        expect(matmul_diagnose(request, buffers, trace) == expected, name);
        expect(trace.path == MatmulPath::None, "rejected call reports no execution path");
        expect(trace.execution_time == std::chrono::nanoseconds::zero(),
               "rejected call clears stale execution time");
        expect_valid_timing(trace);
        expect(c == 99, "rejected diagnostic call preserves C");
    };

    check(desc, {{nullptr, 1}, operands.b, operands.c}, MatmulStatus::NullBuffer, "null A");
    check(desc, {operands.a, {nullptr, 1}, operands.c}, MatmulStatus::NullBuffer, "null B");
    check(desc, {operands.a, operands.b, {nullptr, 1}}, MatmulStatus::NullBuffer, "null C");
    check(desc, {{&a, 0}, operands.b, operands.c}, MatmulStatus::InsufficientCapacity, "short A");
    check(desc, {operands.a, {&b, 0}, operands.c}, MatmulStatus::InsufficientCapacity, "short B");
    check(desc, {operands.a, operands.b, {&c, 0}}, MatmulStatus::InsufficientCapacity, "short C");
    check({1, 1, 0}, {{}, {}, {&c, 0}}, MatmulStatus::InsufficientCapacity, "zero K with short C");

    const auto huge = std::numeric_limits<std::size_t>::max();
    check({huge, 2, 1}, operands, MatmulStatus::SizeOverflow, "overflow C");
    check({2, 1, huge}, operands, MatmulStatus::SizeOverflow, "overflow A");
    check({1, 2, huge}, operands, MatmulStatus::SizeOverflow, "oversized B");
    check({huge / sizeof(float) + 1, 1, 0}, operands, MatmulStatus::SizeOverflow,
          "representable element count with byte overflow");

    const auto byte_overflow = huge / sizeof(float) + 1;
    check({1, 1, byte_overflow}, operands, MatmulStatus::SizeOverflow,
          "input byte span overflows with representable element count");
    const auto max_span_elements =
        static_cast<std::size_t>(std::numeric_limits<std::ptrdiff_t>::max()) / sizeof(float);
    check({1, 2, max_span_elements / 2 + 1}, operands, MatmulStatus::SizeOverflow,
          "B byte span exceeds pointer-difference range while A and C spans are valid");

    check({0, 1, 1, static_cast<MatmulLayout>(1), static_cast<NumericalPolicy>(2)}, operands,
          MatmulStatus::UnsupportedLayout, "layout validated first for empty output");
    check({1, 0, 1, MatmulLayout::RowMajor, static_cast<NumericalPolicy>(2)}, operands,
          MatmulStatus::UnsupportedNumericalPolicy, "policy validated for empty output");
    check({1, 1, 1, static_cast<MatmulLayout>(1)}, operands,
          MatmulStatus::UnsupportedLayout, "unsupported layout");
    check({1, 1, 1, MatmulLayout::RowMajor, static_cast<NumericalPolicy>(2)}, operands,
          MatmulStatus::UnsupportedNumericalPolicy, "unsupported numerical policy");
}

const dispatch::RuleSet test_rules{
    {"test-platform", "test-build", "test-cpu", 1},
    [](const MatmulDesc& desc) -> std::string_view {
        return desc.n == 16 ? "test-n16" : "";
    }
};

void test_candidate_filter() {
    using Fallback = MatmulFallback;
    const MatmulDesc covered{4, 16, 128};
    const dispatch::Capabilities available{test_rules.profile, true, true};
    const auto check = [&](const MatmulDesc& desc, const dispatch::Capabilities& capabilities,
                           const dispatch::RuleSet* rules, Fallback expected) {
        const auto selection = dispatch::select(desc, capabilities, rules);
        expect(selection.path == MatmulPath::StrictIkj && selection.fallback == expected
                   && selection.rule_id.empty(),
               "candidate exclusion returns baseline and expected reason");
    };
    check(covered, {test_rules.profile, false, true}, &test_rules, Fallback::KernelNotBuilt);
    check(covered, {test_rules.profile, true, false}, &test_rules, Fallback::IsaUnavailable);
    check(covered, available, nullptr, Fallback::NoMatchingRule);
    check({4, 15, 128}, available, &test_rules, Fallback::NoMatchingRule);

    auto wrong_profile = available;
    wrong_profile.profile.platform = "another-platform";
    check(covered, wrong_profile, &test_rules, Fallback::ProfileMismatch);
    wrong_profile = available;
    wrong_profile.profile.build = "another-build";
    check(covered, wrong_profile, &test_rules, Fallback::ProfileMismatch);
    wrong_profile = available;
    wrong_profile.profile.cpu_signature = 2;
    check(covered, wrong_profile, &test_rules, Fallback::ProfileMismatch);

    const auto selected = dispatch::select(covered, available, &test_rules);
    expect(selected.path == MatmulPath::StrictSse4x16 && selected.fallback == Fallback::None
               && selected.rule_id == "test-n16",
           "eligible candidate uses the matching rule");

    const float a = 2.0F;
    const float b = 3.0F;
    float output = 99.0F;
    const MatmulOperands operands{{&a, 1}, {&b, 1}, {&output, 1}};
    auto rules = test_rules;
    rules.profile = dispatch::host_capabilities().profile;
    const auto verify_fallback = [&](Fallback expected) {
        MatmulTrace trace;
        output = 99.0F;
        expect(dispatch::run_with_rules({1, 1, 1}, operands, &rules, &trace)
                   == MatmulStatus::Success, "fallback still executes a valid call");
        expect(trace.path == MatmulPath::StrictIkj && trace.fallback == expected
                   && trace.rule_id.empty() && output == 6.0F,
               "fallback trace and result agree");
    };
#ifdef MINI_GPU_EXPECT_DISPATCH_SSE
    verify_fallback(Fallback::NoMatchingRule);
    rules.profile.build = "different-test-build";
    // This rule covers the shape, so only the build mismatch prevents SSE.
    rules.match = [](const MatmulDesc&) -> std::string_view { return "covered"; };
    verify_fallback(Fallback::ProfileMismatch);
#else
    verify_fallback(Fallback::KernelNotBuilt);
#endif
}

#ifdef MINI_GPU_EXPECT_DISPATCH_SSE
void test_sse_execution() {
    const dispatch::RuleSet force_sse{
        dispatch::host_capabilities().profile,
        [](const MatmulDesc&) -> std::string_view { return "test-sse"; }
    };
    enum class Input { Ordinary, Cancellation, Special };
    std::size_t cancellation_tolerance_failures = 0;
    double cancellation_max_error = 0.0;

    const auto verify = [&](const MatmulDesc& desc, const std::vector<float>& a,
                            const std::vector<float>& b, Input input) {
        const auto count = desc.m * desc.n;
        std::vector<float> reference(count), baseline(count);
        std::vector<float> output(count + 2, 99.0F);
        const MatmulOperands operands{
            {a.data() + 1, a.size() - 1}, {b.data() + 1, b.size() - 1}, {output.data() + 1, count}
        };
        matmul_reference(operands.a.data, operands.b.data, reference.data(), desc.m, desc.n, desc.k);
        expect(matmul(desc, {operands.a, operands.b, {baseline.data(), count}})
                   == MatmulStatus::Success, "public baseline status");

        MatmulTrace trace;
        expect(dispatch::run_with_rules(desc, operands, &force_sse, &trace) == MatmulStatus::Success,
               "SSE diagnostic status");
        expect(trace.path == MatmulPath::StrictSse4x16 && trace.fallback == MatmulFallback::None
                   && trace.rule_id == "test-sse", "matched test rule executes real SSE candidate");
        expect_valid_timing(trace);
        expect(output.front() == 99.0F && output.back() == 99.0F, "SSE output bounds");
        const std::vector<float> actual(output.begin() + 1, output.end() - 1);
        const auto strict = test::compare_outputs(actual, baseline);
        expect(strict.classification_mismatches == 0 && strict.signed_zero_mismatches == 0,
               "SSE special values match strict baseline");
        if (input != Input::Special) {
            expect(strict.bitwise_matches == count, "SSE matches strict baseline bit for bit");
        }
        const auto oracle = test::compare_outputs(actual, reference);
        if (input == Input::Ordinary) {
            expect(oracle.tolerance_failures == 0 && oracle.classification_mismatches == 0,
                   "ordinary SSE input meets the double reference tolerance");
        }
        if (input == Input::Cancellation) {
            cancellation_tolerance_failures += oracle.tolerance_failures;
            cancellation_max_error = std::max(cancellation_max_error, oracle.maximum_absolute_error);
        }

        std::fill(output.begin() + 1, output.end() - 1, -123.0F);
        expect(dispatch::run_with_rules(desc, operands, &force_sse) == MatmulStatus::Success,
               "SSE normal status");
        const auto normal = test::compare_outputs(
            {output.begin() + 1, output.end() - 1}, actual
        );
        expect(normal.bitwise_matches == count, "normal and diagnostic SSE results agree");
    };

    std::mt19937 generator(20261110);
    std::uniform_real_distribution<float> sample(-0.5F, 0.5F);
    for (const MatmulDesc desc : {
             MatmulDesc{1, 1, 1}, {3, 16, 128}, {4, 16, 128}, {5, 16, 128},
             {4, 15, 128}, {4, 17, 128}, {4, 16, 127}, {4, 16, 129},
             {5, 17, 129}, {129, 129, 129}
         }) {
        std::vector<float> a(1 + desc.m * desc.k), b(1 + desc.k * desc.n);
        std::generate(a.begin() + 1, a.end(), [&] { return sample(generator); });
        std::generate(b.begin() + 1, b.end(), [&] { return sample(generator); });
        verify(desc, a, b, Input::Ordinary);
    }

    test::run_cancellation_cases(
        [&](const char*, const std::vector<float>& a, const std::vector<float>& b,
            std::size_t m, std::size_t n, std::size_t k) {
            std::vector<float> offset_a(1 + a.size()), offset_b(1 + b.size());
            std::copy(a.begin(), a.end(), offset_a.begin() + 1);
            std::copy(b.begin(), b.end(), offset_b.begin() + 1);
            verify({m, n, k}, offset_a, offset_b, Input::Cancellation);

            constexpr std::size_t rows = 8;
            constexpr std::size_t columns = 16;
            std::vector<float> tiled_a(1 + rows * k), tiled_b(1 + k * columns);
            for (std::size_t row = 0; row < rows; ++row) {
                std::copy_n(a.begin(), k, tiled_a.begin() + 1 + row * k);
            }
            for (std::size_t depth = 0; depth < k; ++depth) {
                std::fill_n(tiled_b.begin() + 1 + depth * columns, columns, b[depth * n]);
            }
            verify({rows, columns, k}, tiled_a, tiled_b, Input::Cancellation);
        }
    );
    std::cout << "Cancellation versus double reference: " << cancellation_tolerance_failures
              << " tolerance failures, max absolute error " << cancellation_max_error << '\n';

    const auto inf = std::numeric_limits<float>::infinity();
    const auto nan = std::numeric_limits<float>::quiet_NaN();
    const auto subnormal = std::numeric_limits<float>::denorm_min();
    std::vector<float> a(1 + 4, 1.0F), b(1 + 16, 1.0F);
    const std::array<float, 5> special{inf, -inf, nan, -0.0F, subnormal};
    std::copy(special.begin(), special.end(), b.begin() + 1);
    verify({4, 16, 1}, a, b, Input::Special);
}
#endif

}  // namespace

int main() {
    try {
        test_known_rectangular_product();
        test_empty_dimensions();
        test_rejected_calls_preserve_output();
        test_candidate_filter();
#ifdef MINI_GPU_EXPECT_DISPATCH_SSE
        test_sse_execution();
#endif
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
    return 0;
}
