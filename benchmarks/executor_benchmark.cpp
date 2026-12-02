#include "executor.hpp"
#include "matmul.hpp"
#include "numerics_metrics.hpp"

#include <algorithm>
#include <array>
#include <atomic>
#include <charconv>
#include <chrono>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <random>
#include <stdexcept>
#include <string_view>
#include <vector>

namespace {

using namespace mini_gpu;
using Clock = std::chrono::steady_clock;

enum class Path { Direct, Matmul, Executor };
constexpr std::array paths{Path::Direct, Path::Matmul, Path::Executor};
constexpr std::array path_names{"direct_ikj", "matmul", "executor"};

template <typename Call>
double measure_batch(std::size_t calls, Call call) {
    const auto start = Clock::now();
    for (std::size_t index = 0; index < calls; ++index) {
        call();
        // Keep repeated calls observable to the compiler without reading C or
        // introducing a hardware fence in just one of the measured paths.
        std::atomic_signal_fence(std::memory_order_seq_cst);
    }
    return std::chrono::duration<double, std::nano>(Clock::now() - start).count();
}

void run_shape(const MatmulDesc& desc, std::mt19937& input, std::mt19937& order) {
    const auto m = desc.m;
    const auto n = desc.n;
    const auto k = desc.k;
    std::vector<float> a(m * k), b(k * n), output(m * n);
    std::uniform_real_distribution<float> sample(-0.5F, 0.5F);
    std::generate(a.begin(), a.end(), [&] { return sample(input); });
    std::generate(b.begin(), b.end(), [&] { return sample(input); });
    const MatmulOperands operands{
        {a.data(), a.size()}, {b.data(), b.size()}, {output.data(), output.size()}
    };
    const MatmulCommand command{desc, operands.a, operands.b, operands.c};
    const Executor executor;

    const auto direct = [&] { matmul_cpu_ikj(a.data(), b.data(), output.data(), m, n, k); };
    MatmulTrace trace;
    std::vector<float> reference(output.size());
    matmul_reference(a.data(), b.data(), reference.data(), m, n, k);
    direct();
    const auto baseline = output;
    const auto oracle = test::compare_outputs(baseline, reference);
    std::fill(output.begin(), output.end(), 99.0F);
    if (oracle.tolerance_failures != 0 || oracle.classification_mismatches != 0
        || matmul_diagnose(desc, operands, trace) != MatmulStatus::Success
        || trace.path != MatmulPath::StrictIkj
        || test::compare_outputs(output, baseline).bitwise_matches != output.size()) {
        throw std::runtime_error("matmul must match direct strict ikj before timing");
    }
    std::fill(output.begin(), output.end(), 99.0F);
    if (executor.execute(command) != MatmulStatus::Success
        || test::compare_outputs(output, baseline).bitwise_matches != output.size()) {
        throw std::runtime_error("executor must match direct strict ikj before timing");
    }

    const auto time = [&](Path path, std::size_t calls) {
        switch (path) {
        case Path::Direct:
            return measure_batch(calls, direct);
        case Path::Matmul:
            return measure_batch(calls, [&] { matmul(desc, operands); });
        case Path::Executor:
            return measure_batch(calls, [&] { executor.execute(command); });
        }
        throw std::logic_error("unknown benchmark path");
    };

    // Warm and calibrate all paths. Use one batch size per shape so that
    // paired samples have the same number of calls.
    constexpr double target_ns = 500000.0;
    constexpr std::size_t max_calls = 65536;
    std::size_t calls = 1;
    for (;;) {
        const auto direct_time = time(Path::Direct, calls);
        const auto matmul_time = time(Path::Matmul, calls);
        const auto executor_time = time(Path::Executor, calls);
        if (std::min({direct_time, matmul_time, executor_time}) >= target_ns
            || calls == max_calls) {
            break;
        }
        calls *= 2;
    }

    // Use every path ordering once per block of six rounds to balance
    // first-position effects without measuring in a fixed repeating order.
    std::array<std::array<Path, 3>, 6> permutations{};
    auto permutation = paths;
    for (auto& entry : permutations) {
        entry = permutation;
        std::next_permutation(permutation.begin(), permutation.end());
    }
    for (std::size_t block = 0; block < 7; ++block) {
        std::shuffle(permutations.begin(), permutations.end(), order);
        for (std::size_t round = 0; round < permutations.size(); ++round) {
            const auto& sequence = permutations[round];
            std::array<double, 3> elapsed{};
            for (std::size_t position = 0; position < sequence.size(); ++position) {
                elapsed[position] = time(sequence[position], calls);
            }
            for (std::size_t position = 0; position < sequence.size(); ++position) {
                const auto name = path_names[static_cast<std::size_t>(sequence[position])];
                std::cout << m << ',' << n << ',' << k << ',' << block * permutations.size() + round
                          << ',' << position << ',' << name << ',' << calls << ','
                          << elapsed[position] << ',' << elapsed[position] / calls << '\n';
            }
        }
    }
}

}  // namespace

int main(int argc, char** argv) {
    try {
        std::uint32_t order_seed = 1;
        if (argc == 2) {
            const std::string_view argument(argv[1]);
            const auto end = argument.data() + argument.size();
            const auto result = std::from_chars(argument.data(), end, order_seed);
            if (result.ec != std::errc{} || result.ptr != end) {
                throw std::invalid_argument("order seed must be an unsigned integer");
            }
        } else if (argc != 1) {
            throw std::invalid_argument("usage: executor_benchmark [order_seed]");
        }

        std::mt19937 input(20261110);
        std::mt19937 order(order_seed);
        std::cout << "m,n,k,round,position,path,calls,elapsed_ns,ns_per_call\n"
                  << std::setprecision(12);
        for (const MatmulDesc desc : {MatmulDesc{1, 1, 1}, {4, 4, 4}, {8, 8, 8}, {16, 16, 16},
                                      {6, 48, 32}, {32, 32, 32}, {64, 64, 64}, {128, 128, 128}}) {
            run_shape(desc, input, order);
        }
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
    return 0;
}
