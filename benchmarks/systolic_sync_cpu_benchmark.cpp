#include "executor.hpp"

#include <array>
#include <atomic>
#include <chrono>
#include <iomanip>
#include <iostream>
#include <stdexcept>

int main() {
    using namespace mini_gpu;
    using Clock = std::chrono::steady_clock;
    constexpr MatmulDesc desc{2, 2, 17};
    std::array<float, desc.m * desc.k> a{};
    std::array<float, desc.k * desc.n> b{};
    std::array<float, desc.m * desc.n> c{};
    // Match packed_vs_unpacked_benchmark.cpp's signed INT8 fixture.
    for (std::size_t i = 0; i < a.size(); ++i) {
        a[i] = static_cast<int>((i * 7) % 251) - 125;
        b[i] = static_cast<int>((i * 13) % 253) - 126;
    }
    const Executor executor;
    const MatmulCommand command{desc, {a.data(), a.size()}, {b.data(), b.size()},
                               {c.data(), c.size()}};
    const auto execute = [&] {
        const auto status = executor.execute(command);
        std::atomic_signal_fence(std::memory_order_seq_cst);
        return status;
    };

    if (execute() != MatmulStatus::Success) {
        throw std::runtime_error("Executor rejected the calibration fixture");
    }
    for (std::size_t i = 0; i < desc.m; ++i) {
        for (std::size_t j = 0; j < desc.n; ++j) {
            int sum = 0;
            for (std::size_t k = 0; k < desc.k; ++k) {
                sum += static_cast<int>(a[i * desc.k + k]) * static_cast<int>(b[k * desc.n + j]);
                // INT18 bounds also fit FP32's exact integer range.
                if (sum < -131072 || sum > 131071) {
                    throw std::runtime_error("fixture exceeds INT18 partial sum range");
                }
            }
            if (c[i * desc.n + j] != static_cast<float>(sum)) {
                throw std::runtime_error("Executor output differs from the exact integer dot product");
            }
        }
    }
    std::cerr << "PASS exact CPU C:";
    for (float value : c) {
        std::cerr << ' ' << value;
    }
    std::cerr << '\n';

    constexpr std::size_t calls = 8192;
    constexpr std::size_t rounds = 42;
    for (std::size_t i = 0; i < 5 * calls; ++i) {
        execute();
    }
    std::cout << "round,calls,elapsed_ns,ns_per_call\n" << std::setprecision(12);
    for (std::size_t round = 1; round <= rounds; ++round) {
        const auto start = Clock::now();
        for (std::size_t i = 0; i < calls; ++i) {
            execute();
        }
        const auto ns = std::chrono::duration<double, std::nano>(Clock::now() - start).count();
        std::cout << round << ',' << calls << ',' << ns << ',' << ns / calls << '\n';
    }
}
