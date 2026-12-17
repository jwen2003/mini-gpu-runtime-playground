#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
out=$1
build=$2
D=experiments/loop_order/audit
sed '/^void clear_output/,$d' benchmarks/loop_order_benchmark.cpp > "$build/control.hpp"
echo '}' >> "$build/control.hpp"
g++ -std=c++17 -O3 -DNDEBUG -fno-fast-math -ffp-contract=off -Iinclude -Itests -I"$build" "$D/scripts/access.cpp" -o "$build/access"
objdump -dC -Mintel --no-show-raw-insn "$build/access" | sed -n '/^[0-9a-f]* <void walk</,/^$/p' > "$out/access.asm"
pipes=$(mktemp -d)
export LOOP_PERF_CTL="$pipes/control" LOOP_PERF_ACK="$pipes/ack"
mkfifo "$LOOP_PERF_CTL" "$LOOP_PERF_ACK"
trap 'rm "$LOOP_PERF_CTL" "$LOOP_PERF_ACK"; rmdir "$pipes"' EXIT
for b in 1 2 3; do
    for mode in '1024 1 ro' '8388608 1 ro' '256 256 ro' '256 256 rw' '256 257 ro' '256 257 rw'; do
        echo "case $b $mode"
        taskset -c 4 perf stat -D -1 --control="fifo:$LOOP_PERF_CTL,$LOOP_PERF_ACK" -x ';' \
          -e '{cycles:u,instructions:u,L1-dcache-loads:u,L1-dcache-load-misses:u}' -- "$build/access" $mode
    done
done > "$out/access.txt" 2>&1
