#pragma once

#include <chrono>
#include <cstddef>
#include <cstdint>
#include <string_view>

namespace mini_gpu {

enum class MatmulLayout { RowMajor };
enum class NumericalPolicy { Strict, AllowReassociation };

struct MatmulDesc {
    std::size_t m = 0;
    std::size_t n = 0;
    std::size_t k = 0;
    MatmulLayout layout = MatmulLayout::RowMajor;
    NumericalPolicy numerical_policy = NumericalPolicy::Strict;
};

// Borrowed contiguous FP32 storage. The caller supplies the capacity in floats.
template <typename T>
struct MatmulBuffer {
    T* data = nullptr;
    std::size_t elements = 0;
};

struct MatmulOperands {
    MatmulBuffer<const float> a, b;
    MatmulBuffer<float> c;
};

enum class MatmulStatus {
    Success,
    UnsupportedLayout,
    UnsupportedNumericalPolicy,
    SizeOverflow,
    NullBuffer,
    InsufficientCapacity
};

enum class MatmulPath { None, EmptyOutput, ZeroOutput, StrictIkj, StrictSse4x16 };

enum class MatmulFallback { None, KernelNotBuilt, IsaUnavailable, ProfileMismatch, NoMatchingRule };

struct MatmulProfile {
    std::string_view platform;
    std::string_view build;
    std::string_view cpu_vendor;
    std::uint32_t cpu_signature = 0;
};

struct MatmulTrace {
    MatmulPath path = MatmulPath::None;
    std::chrono::nanoseconds validation_time{};
    std::chrono::nanoseconds execution_time{};
    std::chrono::nanoseconds total_time{};
    // Selection includes lazy host capability discovery if it has not run yet.
    std::chrono::nanoseconds selection_time{};
    MatmulProfile profile{};
    bool sse4x16_built = false;
    bool sse_available = false;
    MatmulFallback fallback = MatmulFallback::None;
    std::string_view rule_id{};
};

// Computes C = A * B in contiguous FP32 row-major storage. A and B are
// read-only. The caller keeps all accessed ranges valid until return and
// guarantees they are pairwise disjoint. C is ready to read on success.
// Layout and policy are checked first. Empty output touches no buffers.
// Zero K requires only C and writes +0 to its M * N elements.
// Invalid layout or policy, size overflow, missing required pointers, and
// insufficient capacity leave C untouched.
// Nontrivial public calls use strict ikj under either numerical policy.
// Arithmetic uses the caller's floating-point environment. Reproducing the
// strict test results requires default rounding and gradual underflow.
MatmulStatus matmul(const MatmulDesc&, const MatmulOperands&);
// Same contract as matmul(). Overwrites trace on every call using a monotonic
// clock. Validation measures argument checks, selection measures dispatch,
// and execution covers zero-fill or the kernel (including output clearing).
// A phase that does not run reports zero. Total time also includes trace
// bookkeeping up to the final clock read.
MatmulStatus matmul_diagnose(const MatmulDesc&, const MatmulOperands&, MatmulTrace&);

}  // namespace mini_gpu
