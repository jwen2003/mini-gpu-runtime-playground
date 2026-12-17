#!/usr/bin/env bash
# Run from the repository root. Require a new destination to preserve samples.
set -euo pipefail
out=${1:?supply a new output directory}
mkdir "$out"
mkdir "$out"/{raw,summary,assembly,plots}
scripts=experiments/loop_order/scripts
work=$(mktemp -d)
echo "Build directory: $work"
build() {
    cmake -S . -B "$work/$1" -G Ninja -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_EXPORT_COMPILE_COMMANDS=ON -DMINI_GPU_BUILD_DISPATCH_SSE=OFF \
        -DCMAKE_CXX_FLAGS="$2"
    cmake --build "$work/$1" --target loop_order_benchmark loop_order_test
    taskset -c 4 "$work/$1/loop_order_test" > "$out/raw/$3.csv"
}
build main '' numerics
for stage in orders model scan vector; do
    python3 "$scripts/sample.py" "$work/main/loop_order_benchmark" "$out" "$stage"
done
python3 "$scripts/compiler.py" "$work/main" "$out"
build scalar '-fno-tree-loop-vectorize -fno-tree-slp-vectorize' numerics_scalar
python3 "$scripts/sample.py" "$work/scalar/loop_order_benchmark" "$out" scalar
bash "$scripts/environment.sh" "$work/main" "$work/scalar" > "$out/environment.txt"
bash "$scripts/perf.sh" "$work/main/loop_order_benchmark" "$out"
python3 "$scripts/counters.py" "$out"
python3 "$scripts/analyze.py" "$out"
python3 "$scripts/plots.py" "$out"
python3 "$scripts/tables.py" "$out"
