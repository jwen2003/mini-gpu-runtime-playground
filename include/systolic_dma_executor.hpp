#pragma once

#include "buffer.hpp"

#include <chrono>
#include <cstddef>
#include <cstdint>
#include <memory>

namespace mini_gpu {

enum class SystolicDmaStatus {
    Success, NullBuffer, InsufficientCapacity, Busy, InvalidHandle, Timeout, BackendError, UnsupportedWaitMode
};

// Each view contains two consecutive row-major 8x8 matrices. A and B use
// signed INT8. C uses signed INT32 words containing sign-extended INT18 results.
struct SystolicDmaBatch {
    static constexpr std::size_t elements = 2 * 8 * 8;
    BufferView<const std::int8_t> a, b;
    BufferView<std::int32_t> c;
};

class SystolicDmaHandle {
public:
    SystolicDmaHandle() = default;

private:
    friend class SystolicDmaExecutor;
    std::uint64_t ticket_ = 0;
};

struct SystolicDmaResult {
    SystolicDmaStatus status;
    SystolicDmaHandle handle;
};

enum class SystolicDmaMode { CycleDriven, Worker };

struct SystolicDmaEvent {
    unsigned cycle = 0;
    std::chrono::steady_clock::time_point observed{};
};

struct SystolicDmaTrace {
    using Clock = std::chrono::steady_clock;
    Clock::time_point submit_begin{}, submit_end{}, wait_begin{}, published{};
    unsigned cycle_at_wait = 0;
    SystolicDmaEvent accepted, first_c, both_c, done;
};

// One serialized caller and one in-flight batch. In Worker mode a persistent
// worker owns the model, including its construction and destruction.
class SystolicDmaExecutor {
public:
    static constexpr std::size_t default_cycle_budget = 3000;

    explicit SystolicDmaExecutor(SystolicDmaMode mode = SystolicDmaMode::CycleDriven,
                                 bool simulator_csv = true);
    ~SystolicDmaExecutor();
    SystolicDmaExecutor(const SystolicDmaExecutor&) = delete;
    SystolicDmaExecutor& operator=(const SystolicDmaExecutor&) = delete;

    // The caller owns three disjoint ranges, valid and unmodified through a
    // terminal wait. Read C only after success. Submit returns after device
    // acceptance. Busy includes completed batches whose result is unclaimed.
    SystolicDmaResult submit(const SystolicDmaBatch& batch);

    // Default wait uses 3000 simulated cycles or a 5-second wall deadline,
    // respectively. Explicit budgets are supported only in their named mode.
    // Timeout keeps the handle and borrow valid. Success publishes both
    // matrices and consumes the handle. A terminal error leaves C unchanged.
    SystolicDmaStatus wait(SystolicDmaHandle handle);
    SystolicDmaStatus wait(SystolicDmaHandle handle, std::size_t cycle_budget);
    SystolicDmaStatus wait_for(SystolicDmaHandle handle, std::chrono::nanoseconds timeout,
                               SystolicDmaTrace* trace = nullptr);

    // All synchronous entry points reuse submit and wait. On timeout the
    // result carries the still-pending handle for a later wait.
    SystolicDmaResult execute(const SystolicDmaBatch& batch);
    SystolicDmaResult execute(const SystolicDmaBatch& batch, std::size_t cycle_budget);
    SystolicDmaResult execute(const SystolicDmaBatch& batch, SystolicDmaTrace& trace);

private:
    friend struct SystolicDmaTestAccess;
    struct Impl;
    std::unique_ptr<Impl> impl_;
};

}  // namespace mini_gpu
