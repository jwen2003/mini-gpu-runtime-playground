#include "loop_order_cases.hpp"

#include <algorithm>
#include <chrono>
#include <cstring>
#include <iostream>
#include <stdexcept>
#include <string>
#ifdef __linux__
#include <cstdlib>
#include <fcntl.h>
#include <poll.h>
#include <unistd.h>
#endif

using namespace mini_gpu;
using namespace mini_gpu::test;
using Clock = std::chrono::steady_clock;

namespace {
// perf stat owns the events. Wait for its acknowledgement before starting
// the batch and before validating C. Only counter mode opens these FIFOs.
void control(const char* command) {
#ifdef __linux__
    const char* ctl = std::getenv("LOOP_PERF_CTL");
    const char* ack = std::getenv("LOOP_PERF_ACK");
    if (!ctl || !ack) {
        throw std::runtime_error("use scripts/perf.sh for counter mode");
    }
    static const int writer = open(ctl, O_WRONLY | O_NONBLOCK);
    static const int reader = open(ack, O_RDONLY | O_NONBLOCK);
    pollfd fds{reader, POLLIN, 0};
    char response[32]{};
    const auto size = static_cast<ssize_t>(std::strlen(command));
    if (writer < 0 || reader < 0 || write(writer, command, size) != size ||
        poll(&fds, 1, 5000) != 1 || read(reader, response, sizeof(response)) < 3 ||
        std::strncmp(response, "ack", 3)) {
        throw std::runtime_error("perf control failed");
    }
#else
    (void)command;
    throw std::runtime_error("counter mode requires Linux");
#endif
}

void clear_output(const float*, const float*, float* C, size_t m, size_t n, size_t) {
    std::fill_n(C, m * n, 0.0F);
}

struct SamplePlan {
    Order order;
    long long pilot;
    int calls;
    int rounds;
};

size_t dimension(const char* arg) {
    size_t used;
    const auto x = std::stoul(arg, &used);
    if (!x || x > 16384 || arg[used]) {
        throw std::invalid_argument("expected integer in [1,16384]");
    }
    return x;
}
}  // namespace

int main(int argc, char** argv) {
    if (argc != 6 && argc != 7) {
        std::cerr << "M N K all|pair batch, or M N K --counter order calls\n";
        return 1;
    }
    const auto m = dimension(argv[1]), n = dimension(argv[2]), k = dimension(argv[3]);
    const std::string mode = argv[4];
    const bool counter = mode == "--counter";
    if (argc != (counter ? 7 : 6) || (!counter && mode != "all" && mode != "pair")) {
        return 1;
    }
    std::vector<float> A(m * k), B(k * n), C(m * n), strict(m * n);
    initialize(A, B);
    matmul_cpu_ikj(A.data(), B.data(), strict.data(), m, n, k);
    const std::vector<float> zeros(m * n);
    auto measure = [&](Order order, int calls, bool count = false) {
        if (count) {
            control("enable\n");
        }
        const auto start = Clock::now();
        for (int t = 0; t < calls; ++t) {
            order.run(A.data(), B.data(), C.data(), m, n, k);
        }
        const auto end = Clock::now();
        if (count) {
            control("disable\n");
        }
        const auto& expected = order.run == clear_output ? zeros : strict;
        if (std::memcmp(C.data(), expected.data(), C.size() * sizeof(float))) {
            throw std::runtime_error(order.name);
        }
        return std::chrono::duration_cast<std::chrono::nanoseconds>(end - start).count();
    };

    std::vector<Order> selected;
    for (auto order : orders) {
        if (counter ? !std::strcmp(order.name, argv[5]) :
            (mode == "all" || order.run == matmul_cpu_ikj || order.run == matmul_cpu_kij)) {
            selected.push_back(order);
        }
    }
    if (counter) {
        if (selected.size() != 1) {
            return 1;
        }
        measure(selected.front(), 1);
        measure(selected.front(), dimension(argv[6]), true);
        return 0;
    }
    selected.push_back({"zero", clear_output});
    const auto batch = dimension(argv[5]);
    std::mt19937 rng(4100 + batch);
    std::shuffle(selected.begin(), selected.end(), rng);
    std::vector<SamplePlan> plans;
    for (auto order : selected) {
        std::fill(C.begin(), C.end(), -99);
        const auto pilot = std::max<long long>(1, measure(order, 1));
        const int calls = std::clamp<long long>(500000 / pilot, 1, 65536);
        // Keep the central ikj/kij comparison fully paired even on large inputs.
        const bool central = order.run == matmul_cpu_ikj || order.run == matmul_cpu_kij;
        const int rounds = central ? 16 : pilot > 1000000000 ? 4 : pilot > 100000000 ? 8 : 16;
        plans.push_back({order, pilot, calls, rounds});
        if (pilot < 50000000) {
            for (int warm = 0; warm < 4; ++warm) {
                measure(order, calls);
            }
        }
    }
    std::cout << "m,n,k,batch,round,position,order,pilot_ns,calls,elapsed_ns\n";
    for (int round = 1; round <= 16; ++round) {
        // Reverse each shuffled permutation to balance pairwise precedence.
        if (round % 2) {
            std::shuffle(plans.begin(), plans.end(), rng);
        } else {
            std::reverse(plans.begin(), plans.end());
        }
        int position = 0;
        for (auto p : plans) {
            if (round <= p.rounds) {
                const auto ns = measure(p.order, p.calls);
                std::cout << m << ',' << n << ',' << k << ',' << batch << ',' << round
                          << ',' << ++position << ',' << p.order.name << ',' << p.pilot
                          << ',' << p.calls << ',' << ns << '\n';
            }
        }
        std::cout.flush();
    }
}
