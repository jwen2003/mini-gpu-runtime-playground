#include "matmul.hpp"
#include "matmul_dispatch_internal.hpp"
#include "numerics_metrics.hpp"

#include <algorithm>
#include <charconv>
#include <chrono>
#include <iomanip>
#include <iostream>
#include <random>
#include <stdexcept>
#include <string_view>
#include <vector>

namespace {

using namespace mini_gpu;
using Clock = std::chrono::steady_clock;

std::size_t positive_size(std::string_view input) {
    std::size_t value{};
    const auto end = input.data() + input.size();
    const auto parsed = std::from_chars(input.data(), end, value);
    if (parsed.ec != std::errc{} || parsed.ptr != end || value == 0) {
        throw std::invalid_argument("expected a positive integer");
    }
    return value;
}

std::size_t elements(std::size_t rows, std::size_t columns) {
    if (rows > std::vector<float>().max_size() / columns) {
        throw std::invalid_argument("matrix dimensions exceed buffer limits");
    }
    return rows * columns;
}

void measure(const MatmulDesc& desc, unsigned first, bool holdout) {
    const auto m = desc.m, n = desc.n, k = desc.k;
    std::vector<float> a(elements(m, k)), b(elements(k, n)), c(elements(m, n));
    std::vector<float> reference(c.size()), baseline(c.size());
    std::mt19937 generator(20260825);
    std::uniform_real_distribution<float> input(-0.5F, 0.5F);
    for (float& value : a) {
        value = input(generator);
    }
    for (float& value : b) {
        value = input(generator);
    }
    const MatmulOperands operands{{a.data(), a.size()}, {b.data(), b.size()}, {c.data(), c.size()}};
    matmul_reference(a.data(), b.data(), reference.data(), m, n, k);

    const auto& caps = dispatch::host_capabilities();
    const dispatch::RuleSet rules[] = {
        {caps.profile, [](const MatmulDesc&) -> std::string_view { return {}; }},
        {caps.profile, [](const MatmulDesc&) -> std::string_view { return "benchmark-fixed-sse"; }},
        {caps.profile, [](const MatmulDesc& shape) -> std::string_view {
            return shape.m >= 4 && shape.n >= 16 && shape.n % 16 == 0
                ? "v03a-frozen-sse" : "";
        }},
    };
    const unsigned variants = holdout ? 3 : 2;
    const char* names[] = {"strict_ikj", "strict_sse4x16", "automatic"};
    const char* selected[3]{};
    constexpr unsigned orders[][3] = {
        {0, 1, 2}, {2, 1, 0}, {1, 2, 0}, {0, 2, 1}, {2, 0, 1}, {1, 0, 2}
    };
    const auto variant_at = [&](unsigned round, unsigned position) {
        return holdout ? orders[(first + round) % 6][position]
                       : first ^ (round % 2) ^ position;
    };
    const MatmulPath paths[] = {MatmulPath::StrictIkj, MatmulPath::StrictSse4x16};
    const MatmulFallback fallbacks[] = {MatmulFallback::NoMatchingRule, MatmulFallback::None};

    for (unsigned variant = 0; variant < variants; ++variant) {
        MatmulTrace trace;
        if (dispatch::run_with_rules(desc, operands, &rules[variant], &trace) != MatmulStatus::Success
            || (variant < 2 && (trace.path != paths[variant] || trace.fallback != fallbacks[variant]))) {
            throw std::runtime_error("benchmark path did not execute as expected");
        }
        if (trace.path == MatmulPath::StrictSse4x16 && trace.fallback == MatmulFallback::None) {
            selected[variant] = names[1];
        } else if (trace.path == MatmulPath::StrictIkj
                   && trace.fallback == MatmulFallback::NoMatchingRule) {
            selected[variant] = names[0];
        } else {
            throw std::runtime_error("unexpected dispatch path or fallback");
        }
        const auto errors = test::compare_outputs(c, reference);
        if (errors.tolerance_failures || errors.classification_mismatches) {
            throw std::runtime_error("fixed benchmark path failed reference verification");
        }
        if (variant == 0) {
            baseline = c;
        } else if (test::compare_outputs(c, baseline).bitwise_matches != c.size()) {
            throw std::runtime_error("benchmark output differs from strict ikj");
        }
    }

    // Use matched rule objects for both paths so selection and validation
    // stay inside the same call boundary. A null trace disables diagnostics.
    const auto call = [&](unsigned variant) {
        if (dispatch::run_with_rules(desc, operands, &rules[variant]) != MatmulStatus::Success) {
            throw std::runtime_error("timed call failed");
        }
    };
    const auto calls = static_cast<std::size_t>(
        std::clamp(2.0e6 / (2.0 * m * n * k), 1.0, 65536.0)
    );
    constexpr unsigned rounds = 40;
    for (unsigned warmup = 0; warmup < 5; ++warmup) {
        for (std::size_t i = 0; i < calls; ++i) {
            for (unsigned position = 0; position < variants; ++position) {
                call(variant_at(0, position));
            }
        }
    }
    double elapsed[rounds][3]{};
    for (unsigned round = 0; round < rounds; ++round) {
        for (unsigned order = 0; order < variants; ++order) {
            const unsigned variant = variant_at(round, order);
            const auto start = Clock::now();
            for (std::size_t i = 0; i < calls; ++i) {
                call(variant);
            }
            elapsed[round][order] = std::chrono::duration<double, std::nano>(
                Clock::now() - start
            ).count();
        }
    }

    std::cout << std::setprecision(12)
              << "m,n,k,round,position,kernel,calls,elapsed_ns,ns_per_call";
    if (holdout) {
        std::cout << ",selected_kernel,profile_platform,profile_build,cpu_vendor,cpu_signature";
    }
    std::cout << '\n';
    for (unsigned round = 0; round < rounds; ++round) {
        for (unsigned order = 0; order < variants; ++order) {
            const unsigned variant = variant_at(round, order);
            const auto ns = elapsed[round][order];
            std::cout << m << ',' << n << ',' << k << ',' << round + 1 << ',' << order + 1
                      << ',' << names[variant] << ',' << calls << ',' << ns << ',' << ns / calls;
            if (holdout) {
                std::cout << ',' << selected[variant] << ',' << caps.profile.platform
                          << ',' << caps.profile.build << ',' << caps.profile.cpu_vendor
                          << ',' << caps.profile.cpu_signature;
            }
            std::cout << '\n';
        }
    }
}

}  // namespace

int main(int argc, char* argv[]) {
    const std::string_view order = argc == 5 ? argv[4] : "";
    const bool holdout = order == "ABC" || order == "BCA" || order == "CAB";
    if (!holdout && order != "AB" && order != "BA") {
        std::cerr << "Usage: dispatch_benchmark M N K AB|BA|ABC|BCA|CAB\n";
        return 1;
    }
    try {
        const unsigned first = order == "BA" ? 1 : order == "BCA" ? 2 : order == "CAB" ? 4 : 0;
        measure({positive_size(argv[1]), positive_size(argv[2]), positive_size(argv[3])},
                first, holdout);
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
