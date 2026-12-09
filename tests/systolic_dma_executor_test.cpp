#include "systolic_dma_fixture.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <fstream>
#include <iostream>
#include <sstream>
#include <stdexcept>
#include <string>

namespace {

using mini_gpu::SystolicDmaBatch;
using mini_gpu::SystolicDmaExecutor;
using mini_gpu::SystolicDmaStatus;
using Clock = std::chrono::steady_clock;

using namespace systolic_fixture;

template <typename Function>
auto measure(std::ofstream& log, const char* event, Function action) {
    const auto start = Clock::now();
    auto result = action();
    const auto ns = std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now() - start).count();
    log << event << ',' << ns << '\n';
    return result;
}

void run(const std::string& mode, const char* golden) {
    auto a = fixture_input(0);
    auto b = fixture_input(1);
    const auto original_a = a;
    const auto original_b = b;
    Results c;
    c.fill(sentinel);
    const SystolicDmaBatch batch{{a.data(), a.size()}, {b.data(), b.size()}, {c.data(), c.size()}};
    SystolicDmaExecutor executor;
    std::ofstream timing("host_timing.csv");
    require(timing.good(), "cannot write host timing");
    timing << "operation,wall_ns\n";

    require(executor.wait({}) == SystolicDmaStatus::InvalidHandle, "default handle accepted");
    auto invalid = batch;
    invalid.a.data = nullptr;
    require(executor.submit(invalid).status == SystolicDmaStatus::NullBuffer, "accepted null input");
    invalid = batch;
    --invalid.c.elements;
    require(executor.submit(invalid).status == SystolicDmaStatus::InsufficientCapacity,
            "accepted short output");
    require(untouched(c), "validation changed output");

    if (mode == "sync") {
        require(measure(timing, "execute", [&] { return executor.execute(batch); }).status ==
                    SystolicDmaStatus::Success, "synchronous execute failed");
    } else if (mode == "sync_timeout") {
        const auto pending = measure(timing, "execute_timeout", [&] { return executor.execute(batch, 0); });
        require(pending.status == SystolicDmaStatus::Timeout && untouched(c), "sync timeout lost output protection");
        require(executor.submit(batch).status == SystolicDmaStatus::Busy, "sync timeout released pending batch");
        require(measure(timing, "wait_resume", [&] { return executor.wait(pending.handle); }) ==
                    SystolicDmaStatus::Success, "could not resume synchronous timeout");
    } else {
        require(mode == "submit_wait" || mode == "busy_retry", "unknown test mode");
        const auto accepted = measure(timing, "submit", [&] { return executor.submit(batch); });
        require(accepted.status == SystolicDmaStatus::Success && untouched(c), "submit failed or published C");
        if (mode == "busy_retry") {
            Results other;
            other.fill(sentinel);
            auto competing = batch;
            competing.c = {other.data(), other.size()};
            require(executor.wait({}) == SystolicDmaStatus::InvalidHandle, "invalid handle consumed pending batch");
            require(executor.submit(competing).status == SystolicDmaStatus::Busy, "second batch was accepted");
            require(untouched(other) && untouched(c), "busy submission altered a buffer");
            require(measure(timing, "wait_through_cycle_314", [&] { return executor.wait(accepted.handle, 314); }) ==
                        SystolicDmaStatus::Timeout && untouched(c), "published C before final memory B");
            require(measure(timing, "wait_through_cycle_315", [&] { return executor.wait(accepted.handle, 1); }) ==
                        SystolicDmaStatus::Timeout && untouched(c), "final memory B alone ended the wait");
            require(executor.submit(competing).status == SystolicDmaStatus::Busy, "timeout released the buffer borrow");
            require(untouched(other), "rejected output buffer was modified");
        }
        require(measure(timing, "wait", [&] { return executor.wait(accepted.handle); }) ==
                    SystolicDmaStatus::Success, "wait failed");
        require(executor.wait(accepted.handle) == SystolicDmaStatus::InvalidHandle, "completed handle remained valid");
    }
    verify_golden(load_golden(golden), c);
    require(a == original_a && b == original_b, "read-only inputs changed");
    std::cout << "PASS " << mode << ": all 128 published C words match golden by address\n";
}

}  // namespace

void run_threaded_checks(const char* golden);
void run_threaded_benchmark(const char* golden, int host_cpu, int worker_cpu);

int main(int argc, char** argv) {
    try {
        require(argc == 3 || argc == 5, "usage: systolic_dma_executor_test MODE ARCHIVED_C_WORDS [HOST_CPU WORKER_CPU]");
        const std::string mode = argv[1];
        if (mode == "benchmark") {
            require(argc == 5, "benchmark requires CPU IDs");
            run_threaded_benchmark(argv[2], std::stoi(argv[3]), std::stoi(argv[4]));
        } else if (mode == "worker") {
            run_threaded_checks(argv[2]);
        } else {
            run(mode, argv[2]);
        }
    } catch (const std::exception& error) {
        std::cerr << "FAIL: " << error.what() << '\n';
        return 1;
    }
}
