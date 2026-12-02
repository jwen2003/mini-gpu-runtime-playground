#pragma once

#include "matmul_dispatch.hpp"

#include <vector>

namespace mini_gpu {

// A non-owning pointer and capacity in float elements for Buffer or external
// storage. The caller keeps the underlying range alive while it is borrowed.
template <typename T>
using BufferView = MatmulBuffer<T>;

// Owns contiguous FP32 storage.
class Buffer {
public:
    explicit Buffer(std::size_t elements) : storage_(elements) {}

    Buffer(const Buffer&) = delete;
    Buffer& operator=(const Buffer&) = delete;
    Buffer(Buffer&&) noexcept = default;
    Buffer& operator=(Buffer&&) noexcept = default;

    // Keep this owner alive and avoid moving or assigning it while using the view.
    BufferView<float> view() & noexcept {
        return {storage_.data(), storage_.size()};
    }

    BufferView<const float> view() const & noexcept {
        return {storage_.data(), storage_.size()};
    }

    BufferView<float> view() && = delete;
    BufferView<const float> view() const && = delete;

private:
    std::vector<float> storage_;
};

}  // namespace mini_gpu
