#pragma once

#include "systolic_dma_executor.hpp"

#include <algorithm>
#include <array>
#include <fstream>
#include <sstream>
#include <stdexcept>
#include <string>

namespace systolic_fixture {

using mini_gpu::SystolicDmaBatch;
using Gold = std::array<std::uint32_t, SystolicDmaBatch::elements>;

constexpr std::int32_t sentinel = 0x12345678;
using Inputs = std::array<std::int8_t, SystolicDmaBatch::elements>;
using Results = std::array<std::int32_t, SystolicDmaBatch::elements>;

inline void require(bool passed, const char* message) {
    if (!passed) {
        throw std::runtime_error(message);
    }
}

inline Inputs fixture_input(unsigned side) {
    Inputs values;
    for (unsigned i = 0; i < values.size(); ++i) {
        const unsigned task = i / 64;
        const unsigned index = i % 64;
        const bool overflow_fixture =
            task == 0 && (side == 0 ? index < 8 : index % 8 == 0);
        const int value = overflow_fixture ? -128 :
            static_cast<int>((index * (side == 0 ? 19 : 71) + task * 47 + side * 83 + 7) % 251) - 125;
        values[i] = static_cast<std::int8_t>(value);
    }
    return values;
}

inline Gold load_golden(const char* path) {
    Gold output;
    std::ifstream golden(path);
    require(golden.good(), "cannot open archived golden C");
    std::string line;
    std::getline(golden, line);
    require(line == "scenario,cycle,index,address,actual,expected", "unexpected golden CSV header");
    std::size_t count = 0;
    while (std::getline(golden, line)) {
        std::istringstream row(line);
        std::array<std::string, 6> fields;
        for (auto& field : fields) {
            require(static_cast<bool>(std::getline(row, field, ',')), "invalid golden CSV row");
        }
        if (fields[0] != "0") {
            continue;
        }
        require(count < output.size(), "too many golden output words");
        require(std::stoul(fields[2]) == count && std::stoul(fields[3], nullptr, 16) == 0x1ff0 + 4 * count,
                "golden output address mismatch");
        output[count] = static_cast<std::uint32_t>(std::stoul(fields[5], nullptr, 16));
        ++count;
    }
    require(count == output.size(), "missing golden output words");
    return output;
}

inline void verify_golden(const Gold& golden, const Results& output) {
    for (std::size_t i = 0; i < output.size(); ++i) {
        require(static_cast<std::uint32_t>(output[i]) == golden[i],
                "published C does not match golden at the corresponding address");
    }
}

inline bool untouched(const Results& output) {
    return std::all_of(output.begin(), output.end(), [](auto value) { return value == sentinel; });
}

}  // namespace systolic_fixture
