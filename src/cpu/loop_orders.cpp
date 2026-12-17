#include "matmul.hpp"

#include <algorithm>
#include <stdexcept>

namespace mini_gpu {

namespace {

bool prepare(const float* A, const float* B, float* C,
             std::size_t M, std::size_t N, std::size_t K) {
    if (M == 0 || N == 0) {
        return false;
    }
    if (!C) {
        throw std::invalid_argument("matmul: missing output");
    }
    if (K == 0) {
        std::fill_n(C, M * N, 0.0F);
        return false;
    }
    if (!A || !B) {
        throw std::invalid_argument("matmul: missing input");
    }
    return true;
}

}  // namespace

void matmul_cpu_jik(
    const float* A,
    const float* B,
    float* C,
    std::size_t M,
    std::size_t N,
    std::size_t K
) {
    if (!prepare(A, B, C, M, N, K)) {
        return;
    }
    for (std::size_t j = 0; j < N; ++j) {
        for (std::size_t i = 0; i < M; ++i) {
            float sum = 0.0F;
            for (std::size_t k = 0; k < K; ++k) {
                sum += A[i * K + k] * B[k * N + j];
            }
            C[i * N + j] = sum;
        }
    }
}

void matmul_cpu_kij(
    const float* A,
    const float* B,
    float* C,
    std::size_t M,
    std::size_t N,
    std::size_t K
) {
    if (!prepare(A, B, C, M, N, K)) {
        return;
    }
    std::fill_n(C, M * N, 0.0F);
    for (std::size_t k = 0; k < K; ++k) {
        for (std::size_t i = 0; i < M; ++i) {
            const float a = A[i * K + k];
            for (std::size_t j = 0; j < N; ++j) {
                C[i * N + j] += a * B[k * N + j];
            }
        }
    }
}

void matmul_cpu_jki(
    const float* A,
    const float* B,
    float* C,
    std::size_t M,
    std::size_t N,
    std::size_t K
) {
    if (!prepare(A, B, C, M, N, K)) {
        return;
    }
    std::fill_n(C, M * N, 0.0F);
    for (std::size_t j = 0; j < N; ++j) {
        for (std::size_t k = 0; k < K; ++k) {
            const float b = B[k * N + j];
            for (std::size_t i = 0; i < M; ++i) {
                C[i * N + j] += A[i * K + k] * b;
            }
        }
    }
}

void matmul_cpu_kji(
    const float* A,
    const float* B,
    float* C,
    std::size_t M,
    std::size_t N,
    std::size_t K
) {
    if (!prepare(A, B, C, M, N, K)) {
        return;
    }
    std::fill_n(C, M * N, 0.0F);
    for (std::size_t k = 0; k < K; ++k) {
        for (std::size_t j = 0; j < N; ++j) {
            const float b = B[k * N + j];
            for (std::size_t i = 0; i < M; ++i) {
                C[i * N + j] += A[i * K + k] * b;
            }
        }
    }
}

}  // namespace mini_gpu
