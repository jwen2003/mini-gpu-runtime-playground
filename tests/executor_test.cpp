#include "executor.hpp"

#include <array>
#include <cmath>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <type_traits>
#include <utility>

namespace {

using namespace mini_gpu;

static_assert(!std::is_copy_constructible_v<Buffer>);
static_assert(std::is_nothrow_move_constructible_v<Buffer>);
static_assert(std::is_same_v<decltype(std::declval<const Buffer&>().view()),
                             BufferView<const float>>);
static_assert(std::is_same_v<decltype(std::declval<Buffer&>().view()), BufferView<float>>);

void expect(bool condition, const char* message) {
    if (!condition) {
        throw std::runtime_error(message);
    }
}

void test_success_and_reuse() {
    const Executor executor;
    const std::array<float, 6> a{1, 2, 3, 4, 5, 6};
    const std::array<float, 6> b{7, 8, 9, 10, 11, 12};
    Buffer c(5);
    const auto output = c.view();
    auto command = MatmulCommand{{2, 2, 3},
                                 {a.data(), a.size()}, {b.data(), b.size()}, output};
    output.data[4] = 99;

    expect(executor.execute(command) == MatmulStatus::Success, "executor success");
    const std::array<float, 5> expected{58, 64, 139, 154, 99};
    for (std::size_t index = 0; index < expected.size(); ++index) {
        expect(output.data[index] == expected[index], "C is ready and padding is preserved");
    }

    Buffer replacement_a(1);
    Buffer replacement_b(1);
    replacement_a.view().data[0] = 2;
    replacement_b.view().data[0] = 3;
    command = {{1, 1, 1}, std::as_const(replacement_a).view(),
               std::as_const(replacement_b).view(), output};
    expect(executor.execute(command) == MatmulStatus::Success, "executor reuse");
    expect(output.data[0] == 6 && output.data[1] == 64,
           "second command writes only its own output");
}

void test_status_and_empty_dimensions() {
    const Executor executor;
    const float a = 2;
    const float b = 3;
    float c = 99;
    MatmulCommand command{{1, 1, 1}, {&a, 0}, {&b, 1}, {&c, 1}};
    expect(executor.execute(command) == MatmulStatus::InsufficientCapacity,
           "executor forwards capacity error");
    expect(c == 99, "capacity error preserves output");

    const auto huge = std::numeric_limits<std::size_t>::max();
    command.desc = {huge, 2, 1};
    expect(executor.execute(command) == MatmulStatus::SizeOverflow,
           "executor forwards overflow error");
    expect(c == 99, "overflow preserves output");

    expect(executor.execute({{0, 1, 1}, {}, {}, {}}) == MatmulStatus::Success,
           "empty output tolerates empty views");
    expect(executor.execute({{1, 1, 0}, {}, {}, {&c, 1}}) == MatmulStatus::Success,
           "zero K requires only the output view");
    expect(c == 0.0F && !std::signbit(c), "zero K writes positive zero");
}

}  // namespace

int main() {
    try {
        test_success_and_reuse();
        test_status_and_empty_dimensions();
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
    return 0;
}
