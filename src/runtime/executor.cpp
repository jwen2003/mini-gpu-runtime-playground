#include "executor.hpp"

namespace mini_gpu {

MatmulStatus Executor::execute(const MatmulCommand& command) const {
    return matmul(command.desc, {command.a, command.b, command.c});
}

}  // namespace mini_gpu
