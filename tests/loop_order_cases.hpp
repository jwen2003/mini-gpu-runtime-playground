#pragma once

#include "matmul.hpp"

#include <random>
#include <vector>

namespace mini_gpu::test {

struct Order {
    const char* name;
    decltype(&matmul_cpu_ikj) run;
};

inline constexpr Order orders[] = {
    {"ijk", matmul_cpu_ijk}, {"jik", matmul_cpu_jik},
    {"ikj", matmul_cpu_ikj}, {"kij", matmul_cpu_kij},
    {"jki", matmul_cpu_jki}, {"kji", matmul_cpu_kji}
};

inline void initialize(std::vector<float>& A, std::vector<float>& B) {
    std::mt19937 generator(20260825);
    std::uniform_real_distribution<float> distribution(-0.25F, 0.25F);
    for (auto* input : {&A, &B}) {
        for (auto& value : *input) {
            value = distribution(generator);
        }
    }
}

}  // namespace mini_gpu::test
