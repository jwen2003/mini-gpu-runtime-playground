#include "systolic_dma_fixture.hpp"
#include "systolic_dma_test_access.hpp"

#include <chrono>
#include <pthread.h>
#include <sched.h>
#include <tuple>
#include <vector>

namespace {

using namespace std::chrono_literals;
using namespace mini_gpu;
using namespace systolic_fixture;
using Clock = SystolicDmaTrace::Clock;
using Time = Clock::time_point;

constexpr unsigned pairs = 30;
constexpr unsigned warmups = 12;
using Packed = std::array<std::uint8_t, 256>;

std::int64_t ns(Time end, Time begin) {
    return std::chrono::duration_cast<std::chrono::nanoseconds>(end-begin).count();
}

void pin(pthread_t thread, int cpu) {
    require(cpu >= 0 && cpu < CPU_SETSIZE, "invalid CPU number");
    cpu_set_t mask;
    CPU_ZERO(&mask);
    CPU_SET(cpu, &mask);
    require(pthread_setaffinity_np(thread, sizeof(mask), &mask) == 0, "setting CPU affinity failed");
    CPU_ZERO(&mask);
    require(pthread_getaffinity_np(thread, sizeof(mask), &mask) == 0
            && CPU_COUNT(&mask) == 1 && CPU_ISSET(cpu, &mask), "unexpected CPU affinity");
}

// Each round consumes the previous PRNG state and contributes to a digest.
// The caller validates the final bytes as well as the digest across each pair.
std::uint32_t prepare_next(Packed& data, std::uint32_t state, unsigned rounds) {
    std::uint32_t digest = 2166136261u;
    for (unsigned round = 0; round < rounds; ++round) {
        for (auto& byte : data) {
            state ^= state << 13;
            state ^= state >> 17;
            state ^= state << 5;
            byte = static_cast<std::uint8_t>(state);
            digest = (digest ^ byte) * 16777619u;
        }
    }
    return digest;
}

std::uint32_t postprocess(const Results& c, Packed& data) {
    std::uint32_t digest = 2166136261u;
    for (std::size_t i = 0; i < c.size(); ++i) {
        const auto word = static_cast<std::uint32_t>(c[i]);
        data[2*i] = static_cast<std::uint8_t>(word ^ (word >> 8));
        data[2*i+1] = static_cast<std::uint8_t>(word >> 3);
        digest = (digest ^ data[2*i]) * 16777619u;
        digest = (digest ^ data[2*i+1]) * 16777619u;
    }
    return digest;
}

struct Sample {
    SystolicDmaTrace dma;
    Time begin, finish, work_begin, work_end;
    Packed data{};
    std::uint32_t digest = 0;
};

Sample sample(SystolicDmaExecutor& executor, const SystolicDmaBatch& batch, Results& c,
              const Gold& golden, bool dependent, bool alternate, unsigned rounds, unsigned seed) {
    c.fill(sentinel);
    Sample s;
    const auto work = [&] {
        s.work_begin = Clock::now();
        s.digest = dependent ? postprocess(c, s.data) : prepare_next(s.data, seed, rounds);
        s.work_end = Clock::now();
    };

    s.begin = Clock::now();
    SystolicDmaStatus status;
    if (dependent && !alternate) {
        status = executor.execute(batch, s.dma).status;
    } else {
        const auto pending = executor.submit(batch);
        require(pending.status == SystolicDmaStatus::Success, "benchmark submit failed");
        if (!dependent && alternate) {
            work();
        }
        status = executor.wait_for(pending.handle, 5s, &s.dma);
    }
    require(status == SystolicDmaStatus::Success, "benchmark wait failed");
    if (dependent || !alternate) {
        work();
    }
    s.finish = Clock::now();

    verify_golden(golden, c);
    require(s.dma.first_c.cycle == 200 && s.dma.both_c.cycle == 315 && s.dma.done.cycle == 317,
            "device baselines differ");
    require(s.dma.submit_begin >= s.begin && s.dma.accepted.observed <= s.dma.submit_end
            && s.dma.accepted.observed < s.dma.first_c.observed
            && s.dma.first_c.observed < s.dma.both_c.observed
            && s.dma.both_c.observed <= s.dma.done.observed && s.dma.done.observed <= s.dma.published
            && s.dma.wait_begin <= s.dma.published && s.dma.published <= s.finish,
            "invalid benchmark events");
    require(dependent || !alternate ? s.dma.published <= s.work_begin : s.work_end <= s.dma.wait_begin,
            "host work at an invalid boundary");
    return s;
}

std::int64_t median(std::vector<std::int64_t> values) {
    std::sort(values.begin(), values.end());
    return values[values.size()/2];
}

std::int64_t measure_work(unsigned count, const Gold& guard) {
    std::vector<std::int64_t> durations;
    Packed output{};
    unsigned retained = 0;
    for (unsigned rep = 0; rep < 7; ++rep) {
        const auto start = Clock::now();
        const auto digest = prepare_next(output, guard[rep] ^ (rep+1), count);
        const auto end = Clock::now();
        retained ^= digest + output[rep];
        durations.push_back(ns(end, start));
    }
    // Compiler barrier keeps calibrated outputs observable without timed I/O.
    asm volatile("" : : "r"(retained) : "memory");
    return median(durations);
}

void write_sample(std::ofstream& out, const char* group, const char* level, unsigned pair,
                  unsigned position, const char* route, unsigned rounds, unsigned seed,
                  const Sample& s, Time epoch) {
    const auto& d = s.dma;
    out << group << ',' << level << ',' << pair << ',' << position << ',' << route << ',' << rounds
        << ',' << seed << ',' << s.digest << ',' << d.cycle_at_wait << ',' << d.first_c.cycle
        << ',' << d.both_c.cycle << ',' << d.done.cycle;
    for (const auto time : {s.begin, d.submit_begin, d.accepted.observed, d.submit_end,
                           d.first_c.observed, d.both_c.observed, d.done.observed,
                           d.wait_begin, d.published, s.work_begin, s.work_end, s.finish}) {
        out << ',' << ns(time, epoch);
    }
    out << '\n';
}

}  // namespace

void run_threaded_benchmark(const char* golden_file, int host_cpu, int worker_cpu) {
    require(host_cpu != worker_cpu, "place host and worker on separate logical CPUs");
    const auto epoch = Clock::now();
    pin(pthread_self(), host_cpu);
    SystolicDmaExecutor executor(SystolicDmaMode::Worker, false);
    pin(SystolicDmaTestAccess::worker_handle(executor), worker_cpu);
    const auto a = fixture_input(0);
    const auto b = fixture_input(1);
    const auto golden = load_golden(golden_file);
    Results output;
    const SystolicDmaBatch batch{{a.data(), a.size()}, {b.data(), b.size()}, {output.data(), output.size()}};
    std::vector<std::int64_t> duration;
    for (unsigned round = 0; round < warmups; ++round) {
        const auto run = sample(executor, batch, output, golden, false, round % 2, 0, round+1);
        duration.push_back(ns(run.dma.done.observed, run.dma.accepted.observed));
    }
    const auto device_ns = median(duration);
    std::ofstream calibration("calibration.csv");
    require(calibration.good(), "cannot open calibration");
    calibration << "level,rounds,target_ns,pilot_work_median_ns,pilot_device_median_ns,host_cpu,worker_cpu,warmups,pairs\n";

    std::ofstream out("samples.csv");
    require(out.good(), "cannot open samples");
    out << "group,level,pair,position,route,rounds,seed,digest,cycle_at_wait,first_c_cycle,both_c_cycle,done_cycle,"
           "begin_ns,submit_begin_ns,accepted_ns,submit_end_ns,first_c_ns,both_c_ns,done_ns,wait_begin_ns,"
           "published_ns,work_begin_ns,work_end_ns,finish_ns\n";
    for (const auto& [level, numerator, denominator] :
         {std::tuple{"zero",0,1}, {"short",1,4}, {"near",1,1}, {"long",3,1}}) {
        const auto target = device_ns*numerator/denominator;
        auto rounds = numerator == 0 ? 0u : 256u;
        auto work_ns = measure_work(rounds, golden);
        for (unsigned refine = 0; numerator && refine < 4; ++refine) {
            if (work_ns >= target*9/10 && work_ns <= target*11/10) {
                break;
            }
            rounds = static_cast<unsigned>(std::clamp<std::int64_t>(rounds * target / std::max<std::int64_t>(work_ns, 1), 1, 200000));
            work_ns = measure_work(rounds, golden);
        }
        calibration << level << ',' << rounds << ',' << target << ',' << work_ns << ',' << device_ns
                    << ',' << host_cpu << ',' << worker_cpu << ',' << warmups << ',' << pairs << '\n';

        for (unsigned pair = 0; pair < pairs; ++pair) {
            const auto seed = 0x93583201u + pair;
            const bool reverse = pair % 2;
            const auto first = sample(executor, batch, output, golden, false, reverse, rounds, seed);
            const auto second = sample(executor, batch, output, golden, false, !reverse, rounds, seed);
            require(first.digest == second.digest && first.data == second.data, "next batch input differs");
            write_sample(out, "A", level, pair, 0, reverse ? "async" : "serial", rounds, seed, first, epoch);
            write_sample(out, "A", level, pair, 1, reverse ? "serial" : "async", rounds, seed, second, epoch);
        }
    }

    for (unsigned pair = 0; pair < pairs; ++pair) {
        const bool reverse = pair % 2;
        const auto first = sample(executor, batch, output, golden, true, reverse, 0, 0);
        const auto second = sample(executor, batch, output, golden, true, !reverse, 0, 0);
        require(first.digest == second.digest && first.data == second.data, "C postprocess differs");
        write_sample(out, "B", "dependent", pair, 0, reverse ? "explicit" : "execute", 0, 0, first, epoch);
        write_sample(out, "B", "dependent", pair, 1, reverse ? "execute" : "explicit", 0, 0, second, epoch);
    }
}
