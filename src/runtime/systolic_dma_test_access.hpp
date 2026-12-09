#pragma once

#include "systolic_dma_executor.hpp"
#include <thread>

namespace mini_gpu {

// Test-only gate. With the gate closed the worker still accepts a batch,
// then waits before progressing it. Performance runs never close the gate.
struct SystolicDmaTestAccess {
    static void pause_after_accept(SystolicDmaExecutor&, bool pause);
    static bool await_done(SystolicDmaExecutor&, std::chrono::milliseconds timeout);
    static std::thread::native_handle_type worker_handle(SystolicDmaExecutor&);
};

}  // namespace mini_gpu
