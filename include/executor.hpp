#pragma once

#include "buffer.hpp"

namespace mini_gpu {

// Stores the descriptor and borrowed views by value. The buffers remain
// owned by the caller or their Buffer objects.
struct MatmulCommand {
    MatmulDesc desc;
    BufferView<const float> a, b;
    BufferView<float> c;
};

class Executor {
public:
    // Executes synchronously and returns the matmul() status. The caller keeps
    // accessed ranges valid and pairwise disjoint until return. View capacities
    // are in floats. C is ready to read on success and unchanged on any
    // validation error documented by matmul(). The views are only borrowed
    // for this call.
    MatmulStatus execute(const MatmulCommand& command) const;
};

}  // namespace mini_gpu
