#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
git rev-parse HEAD
git status -sb --untracked-files=no
uname -srmo
head -1 /etc/os-release
g++ --version | head -1
cmake --version | head -1
python3 --version
taskset -c 4 grep Cpus_allowed_list /proc/self/status
lscpu
lscpu -C
for b in "$@"; do
  grep -E '^(CMAKE_BUILD_TYPE|MINI_GPU_BUILD_DISPATCH_SSE)' "$b/CMakeCache.txt"
  grep '"command"' "$b/compile_commands.json" | grep -E '(reference|ijk|ikj|loop_orders|loop_order_test|loop_order_benchmark)\.cpp"' | sed "s|$PWD|<REPO>|g"
done
