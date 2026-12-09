#include "systolic_dma_fixture.hpp"
#include "systolic_dma_test_access.hpp"

#include <chrono>
#include <iostream>

using namespace std::chrono_literals;
using namespace mini_gpu;
using namespace systolic_fixture;

void run_threaded_checks(const char* golden_file) {
    const auto golden = load_golden(golden_file);
    const auto a = fixture_input(0);
    const auto b = fixture_input(1);
    Results c, other;
    c.fill(sentinel);
    other.fill(sentinel);
    SystolicDmaBatch first{{a.data(), a.size()}, {b.data(), b.size()}, {c.data(), c.size()}};
    auto second = first;
    second.c.data = other.data();
    SystolicDmaExecutor executor(SystolicDmaMode::Worker);

    SystolicDmaTestAccess::pause_after_accept(executor, true);
    const auto accepted = executor.submit(first);
    require(accepted.status == SystolicDmaStatus::Success, "worker did not accept A");
    require(executor.submit(second).status == SystolicDmaStatus::Busy, "B entered while A executing");
    require(executor.wait_for({}, 2ms) == SystolicDmaStatus::InvalidHandle, "invalid handle advanced A");
    require(executor.wait(accepted.handle, 1) == SystolicDmaStatus::UnsupportedWaitMode,
            "cycle budget unexpectedly applies to worker");
    require(executor.wait_for(accepted.handle, 2ms) == SystolicDmaStatus::Timeout, "worker timeout lost");
    require(untouched(c) && untouched(other), "borrow changed during first timeout");
    SystolicDmaTestAccess::pause_after_accept(executor, false);
    require(SystolicDmaTestAccess::await_done(executor, 5s), "A could not finish before wait");
    require(executor.submit(second).status == SystolicDmaStatus::Busy, "B entered before A publication");
    require(untouched(c) && untouched(other), "background result escaped before wait");
    SystolicDmaTrace trace;
    require(executor.wait_for(accepted.handle, 5s, &trace) == SystolicDmaStatus::Success, "A wait failed");
    require(trace.done.observed < trace.wait_begin && trace.cycle_at_wait == 317,
            "A was not already finished at wait");
    require(executor.wait(accepted.handle) == SystolicDmaStatus::InvalidHandle, "stale A handle survived");
    verify_golden(golden, c);
    require(untouched(other), "rejected B was modified");

    const auto accepted_b = executor.submit(second);
    require(accepted_b.status == SystolicDmaStatus::Success, "B did not accept after A wait");
    require(executor.wait(accepted_b.handle) == SystolicDmaStatus::Success, "B wait failed");
    verify_golden(golden, other);

    std::ofstream events("host_checks.csv");
    require(events.good(), "cannot open worker checks");
    events << "event,result\n"
           << "submit_A,accepted\n"
           << "submit_B_while_A_running,Busy\n"
           << "wait_A_with_gate,Timeout\n"
           << "A_done_before_wait,yes\n"
           << "submit_B_before_wait_A,Busy\n"
           << "wait_A,published\n"
           << "submit_B_after_wait_A,accepted\n"
           << "wait_B,published\n";
    std::cout << "PASS worker: both Busy boundaries, timeout, and two golden batches\n";
}
