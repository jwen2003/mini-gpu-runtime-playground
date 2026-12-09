#include "systolic_dma_executor.hpp"
#include "systolic_dma_test_access.hpp"

#include "Vtb_systolic_axi_dma_top.h"
#include "verilated.h"

#include <algorithm>
#include <array>
#include <atomic>
#include <condition_variable>
#include <mutex>
#include <thread>

namespace mini_gpu {
namespace {

using Clock = SystolicDmaTrace::Clock;
using Words = std::array<std::int32_t, SystolicDmaBatch::elements>;
constexpr auto worker_timeout = std::chrono::seconds(5);
std::atomic<std::uint64_t> next_ticket{1};

class Device {
public:
    explicit Device(bool csv) : dut_{configure_context()} {
        dut_.clk = 0;
        dut_.rst_n = 0;
        dut_.submit_valid = 0;
        dut_.host_wait_success = 0;
        dut_.host_trace_enabled = csv;
        dut_.eval();
    }

    ~Device() { dut_.final(); }

    bool accept(const SystolicDmaBatch& input) {
        dut_.rst_n = 0;
        for (int edge = 0; edge < 3; ++edge) {
            tick();
        }
        for (std::size_t i = 0; i < SystolicDmaBatch::elements; ++i) {
            dut_.host_a[i] = static_cast<std::uint8_t>(input.a.data[i]);
            dut_.host_b[i] = static_cast<std::uint8_t>(input.b.data[i]);
        }
        dut_.a_base = 0x0ff4;
        dut_.b_base = 0x1400;
        dut_.c_base = 0x1ff0;
        dut_.rst_n = 1;
        dut_.eval();
        if (!dut_.submit_ready) {
            return false;
        }
        dut_.submit_valid = 1;
        dut_.eval();
        tick();
        dut_.submit_valid = 0;
        dut_.eval();
        return dut_.busy;
    }

    void tick() {
        context_.timeInc(1);
        dut_.clk = 1;
        dut_.eval();
        context_.timeInc(1);
        dut_.clk = 0;
        dut_.eval();
    }

    bool busy() const { return dut_.busy; }
    bool success() const { return dut_.done && !dut_.error; }
    unsigned cycle() const { return dut_.host_cycle; }
    unsigned first_c() const { return dut_.host_first_c; }
    unsigned both_c() const { return dut_.host_both_c; }

    Words results() const {
        Words result;
        for (std::size_t i = 0; i < result.size(); ++i) {
            const auto word = dut_.result_memory[i];
            result[i] = static_cast<std::int32_t>(word & 0x7fffffffu)
                      + ((word & 0x80000000u) ? INT32_MIN : 0);
        }
        return result;
    }

    void trace_inline_publication() {
        dut_.host_wait_success = 1;
        dut_.eval();
        dut_.host_wait_success = 0;
        dut_.eval();
    }

private:
    VerilatedContext* configure_context() {
        context_.threads(1);
        return &context_;
    }

    VerilatedContext context_;
    Vtb_systolic_axi_dma_top dut_;
};

SystolicDmaResult complete(SystolicDmaResult result, SystolicDmaStatus status) {
    result.status = status;
    if (status != SystolicDmaStatus::Timeout) {
        result.handle = {};
    }
    return result;
}

}  // namespace

struct SystolicDmaExecutor::Impl {
    Impl(SystolicDmaMode selected, bool csv) : mode(selected) {
        if (mode == SystolicDmaMode::Worker) {
            worker = std::thread([this, csv] { run_worker(csv); });
        } else {
            inline_device = std::make_unique<Device>(csv);
        }
    }

    ~Impl() {
        if (worker.joinable()) {
            {
                std::lock_guard<std::mutex> lock(mutex);
                stopping.store(true, std::memory_order_relaxed);
            }
            changed.notify_all();
            worker.join();
        }
    }

    void run_worker(bool csv) {
        try {
            Device device(csv);
            std::unique_lock<std::mutex> lock(mutex);
            for (;;) {
                changed.wait(lock, [&] { return stopping || queued; });
                if (stopping) {
                    return;
                }
                const auto command = batch;
                queued = false;
                lock.unlock();
                const bool did_accept = device.accept(command);
                const SystolicDmaEvent accept_stamp{0, Clock::now()};
                lock.lock();
                accepted = did_accept;
                acceptance_checked = true;
                trace.accepted = did_accept ? accept_stamp : SystolicDmaEvent{};
                progress.store(device.cycle(), std::memory_order_relaxed);
                finished = !did_accept;
                ok = false;
                changed.notify_all();
                if (!did_accept) {
                    continue;
                }
                if (paused) {
                    changed.wait(lock, [&] { return stopping || !paused; });
                }
                lock.unlock();

                SystolicDmaEvent first, both;
                while (device.busy() && !stopping.load(std::memory_order_relaxed)) {
                    device.tick();
                    progress.store(device.cycle(), std::memory_order_relaxed);
                    if (first.cycle == 0 && device.first_c()) {
                        first = {device.first_c(), Clock::now()};
                    }
                    if (both.cycle == 0 && device.both_c()) {
                        both = {device.both_c(), Clock::now()};
                    }
                }
                if (stopping.load(std::memory_order_relaxed)) {
                    return;
                }
                const SystolicDmaEvent done{device.cycle(), Clock::now()};
                const bool success = device.success();
                lock.lock();
                ok = success;
                if (success) {
                    words = device.results();
                }
                trace.first_c = first;
                trace.both_c = both;
                trace.done = done;
                finished = true;
                changed.notify_all();
            }
        } catch (...) {
            // A thrown backend failure discards the model. Wake callers and
            // reject later work rather than retrying on an unknown device.
            std::lock_guard<std::mutex> lock(mutex);
            broken = true;
            finished = true;
            ok = false;
            changed.notify_all();
        }
    }

    const SystolicDmaMode mode;
    std::unique_ptr<Device> inline_device;
    SystolicDmaHandle active;
    SystolicDmaBatch batch;
    std::mutex mutex;
    std::condition_variable changed;
    std::atomic<bool> stopping{false};
    std::atomic<unsigned> progress{0};
    bool queued = false, accepted = false, acceptance_checked = false;
    bool finished = false, ok = false, broken = false, paused = false;
    Words words{};
    SystolicDmaTrace trace;
    std::thread worker;
};

SystolicDmaExecutor::SystolicDmaExecutor(SystolicDmaMode mode, bool csv)
    : impl_(std::make_unique<Impl>(mode, csv)) {}
SystolicDmaExecutor::~SystolicDmaExecutor() = default;

SystolicDmaResult SystolicDmaExecutor::submit(const SystolicDmaBatch& batch) {
    const auto begin = Clock::now();
    auto& sim = *impl_;
    if (sim.active.ticket_) {
        return {SystolicDmaStatus::Busy, {}};
    }
    if (!batch.a.data || !batch.b.data || !batch.c.data) {
        return {SystolicDmaStatus::NullBuffer, {}};
    }
    if (std::min({batch.a.elements, batch.b.elements, batch.c.elements}) < SystolicDmaBatch::elements) {
        return {SystolicDmaStatus::InsufficientCapacity, {}};
    }

    if (sim.mode == SystolicDmaMode::Worker) {
        std::unique_lock<std::mutex> lock(sim.mutex);
        if (sim.broken) {
            return {SystolicDmaStatus::BackendError, {}};
        }
        sim.batch = batch;
        sim.acceptance_checked = false;
        sim.finished = false;
        sim.trace = {};
        sim.trace.submit_begin = begin;
        sim.queued = true;
        sim.changed.notify_all();
        sim.changed.wait(lock, [&] { return sim.acceptance_checked || sim.broken; });
        if (!sim.acceptance_checked || !sim.accepted) {
            sim.batch = {};
            return {SystolicDmaStatus::BackendError, {}};
        }
        sim.trace.submit_end = Clock::now();
    } else {
        if (!sim.inline_device->accept(batch)) {
            return {SystolicDmaStatus::BackendError, {}};
        }
        sim.batch = batch;
    }
    sim.active.ticket_ = next_ticket.fetch_add(1, std::memory_order_relaxed);
    return {SystolicDmaStatus::Success, sim.active};
}

SystolicDmaStatus SystolicDmaExecutor::wait(SystolicDmaHandle handle) {
    return impl_->mode == SystolicDmaMode::Worker
        ? wait_for(handle, worker_timeout) : wait(handle, default_cycle_budget);
}

SystolicDmaStatus SystolicDmaExecutor::wait(SystolicDmaHandle handle, std::size_t cycle_budget) {
    auto& sim = *impl_;
    if (!handle.ticket_ || handle.ticket_ != sim.active.ticket_) {
        return SystolicDmaStatus::InvalidHandle;
    }
    if (sim.mode != SystolicDmaMode::CycleDriven) {
        return SystolicDmaStatus::UnsupportedWaitMode;
    }
    auto& device = *sim.inline_device;
    while (device.busy() && cycle_budget) {
        device.tick();
        --cycle_budget;
    }
    if (device.busy()) {
        return SystolicDmaStatus::Timeout;
    }
    const auto output = sim.batch.c;
    sim.active = {};
    sim.batch = {};
    if (!device.success()) {
        return SystolicDmaStatus::BackendError;
    }
    const auto words = device.results();
    std::copy(words.begin(), words.end(), output.data);
    device.trace_inline_publication();
    return SystolicDmaStatus::Success;
}

SystolicDmaStatus SystolicDmaExecutor::wait_for(SystolicDmaHandle handle, std::chrono::nanoseconds timeout,
                                                SystolicDmaTrace* trace) {
    auto& sim = *impl_;
    if (!handle.ticket_ || handle.ticket_ != sim.active.ticket_) {
        return SystolicDmaStatus::InvalidHandle;
    }
    if (sim.mode != SystolicDmaMode::Worker) {
        return SystolicDmaStatus::UnsupportedWaitMode;
    }
    const auto begin = Clock::now();
    const auto cycle = sim.progress.load(std::memory_order_relaxed);
    std::unique_lock<std::mutex> lock(sim.mutex);
    const auto deadline = begin + std::clamp(timeout, std::chrono::nanoseconds::zero(),
                                              Clock::time_point::max() - begin);
    if (!sim.changed.wait_until(lock, deadline, [&] { return sim.finished; })) {
        return SystolicDmaStatus::Timeout;
    }

    const auto output = sim.batch.c;
    sim.active = {};
    sim.batch = {};
    if (!sim.ok) {
        return SystolicDmaStatus::BackendError;
    }
    std::copy(sim.words.begin(), sim.words.end(), output.data);
    if (trace) {
        *trace = sim.trace;
        trace->wait_begin = begin;
        trace->cycle_at_wait = cycle;
        trace->published = Clock::now();
    }
    return SystolicDmaStatus::Success;
}

SystolicDmaResult SystolicDmaExecutor::execute(const SystolicDmaBatch& batch) {
    auto result = submit(batch);
    return result.status == SystolicDmaStatus::Success ? complete(result, wait(result.handle)) : result;
}

SystolicDmaResult SystolicDmaExecutor::execute(const SystolicDmaBatch& batch, std::size_t cycle_budget) {
    if (impl_->mode != SystolicDmaMode::CycleDriven) {
        return {SystolicDmaStatus::UnsupportedWaitMode, {}};
    }
    auto result = submit(batch);
    return result.status == SystolicDmaStatus::Success
        ? complete(result, wait(result.handle, cycle_budget)) : result;
}

SystolicDmaResult SystolicDmaExecutor::execute(const SystolicDmaBatch& batch, SystolicDmaTrace& trace) {
    if (impl_->mode != SystolicDmaMode::Worker) {
        return {SystolicDmaStatus::UnsupportedWaitMode, {}};
    }
    auto result = submit(batch);
    return result.status == SystolicDmaStatus::Success
        ? complete(result, wait_for(result.handle, worker_timeout, &trace)) : result;
}

void SystolicDmaTestAccess::pause_after_accept(SystolicDmaExecutor& executor, bool pause) {
    auto& sim = *executor.impl_;
    std::lock_guard<std::mutex> lock(sim.mutex);
    sim.paused = pause;
    sim.changed.notify_all();
}

bool SystolicDmaTestAccess::await_done(SystolicDmaExecutor& executor, std::chrono::milliseconds timeout) {
    auto& sim = *executor.impl_;
    std::unique_lock<std::mutex> lock(sim.mutex);
    return sim.changed.wait_for(lock, timeout, [&] { return sim.finished; }) && sim.ok;
}

std::thread::native_handle_type SystolicDmaTestAccess::worker_handle(SystolicDmaExecutor& executor) {
    return executor.impl_->worker.native_handle();
}

}  // namespace mini_gpu
