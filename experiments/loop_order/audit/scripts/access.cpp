// Isolate scalar architectural accesses. Reuse only the FIFO control helper
// from the measured harness via a generated header in the scratch build.
#include "control.hpp"

template<bool write>
__attribute__((noinline)) void walk(volatile float* p, size_t count, size_t stride) {
    for (size_t i = 0; i < count; ++i) {
        float v = p[i * stride];
        if constexpr (write) {
            p[i * stride] = v + 1.0F;
        }
    }
}

int main(int argc, char** argv) {
    if (argc != 4) return 1;
    size_t n = std::stoul(argv[1]), step = std::stoul(argv[2]);
    auto run = std::string(argv[3]) == "rw" ? walk<true> : walk<false>;
    constexpr size_t total = 1u << 24;
    if (!n || total % n || step == 0 || step > 257 || n > total / step) return 1;
    std::vector<float> data(n * step, 1);
    run(data.data(), n, step);
    control("enable\n");
    for (size_t r = 0; r < total / n; ++r) run(data.data(), n, step);
    control("disable\n");
    return data.front() == (run == walk<true> ? 2 + total / n : 1) ? 0 : 1;
}
