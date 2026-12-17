#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
out=${1:?new raw directory}
build=${2:?Release build path}
mkdir "$out"
exe=$build/loop_order_benchmark
D=experiments/loop_order/audit
# Keep the original pair harness, excluding its additional zero-only control.
sed '/selected.push_back({"zero", clear_output});/d' benchmarks/loop_order_benchmark.cpp > "$build/pair.cpp"
g++ -std=c++17 -O3 -DNDEBUG -fno-fast-math -ffp-contract=off -Iinclude -Itests "$build/pair.cpp" "$build/libmatmul_cpu.a" -o "$build/pair"
{
    date -u
    uname -a | sed "s@^Linux [^ ]*@Linux <host>@"
    lscpu
    head -n 27 /proc/cpuinfo
    perf --version
    cat /proc/sys/kernel/perf_event_paranoid
    for d in /sys/bus/event_source/devices/*; do echo "$d $(cat "$d/type")"; done
    grep -H . /sys/bus/event_source/devices/{cpu/{caps,format},msr/events}/*
    taskset -c 4 grep Cpus_allowed_list /proc/self/status
    sha256sum "$exe" "$build/pair" "$build/libmatmul_cpu.a"
    perf list --details | grep -i -A5 -E '^  (cycles|instructions|cache-|l1-dcache|dtlb-|ls_dc_accesses|ls_l1_d_tlb_miss|l2_request_g1|l2_cache_req_stat|l2_cache_accesses_from_dc)'
} > "$out/platform.txt"
for ev in cycles instructions cache-references cache-misses L1-dcache-loads L1-dcache-load-misses dTLB-loads dTLB-load-misses; do
    taskset -c 4 perf stat -vv -e "$ev:u" -- true
done > "$out/attrs.txt" 2>&1
for b in 1 2; do
    for shape in '1024 1024 1024' '4 256 4096' '4096 256 4'; do
        echo "batch $b $shape $(date -u -Iseconds)" >> "$out/process.txt"
        taskset -c 4 perf stat -x ';' -e cycles:u,instructions:u,task-clock,context-switches,cpu-migrations,page-faults -- "$build/pair" $shape pair "$b" >> "$out/timing.csv" 2>> "$out/process.txt"
    done
done
pipes=$(mktemp -d)
export LOOP_PERF_CTL="$pipes/control" LOOP_PERF_ACK="$pipes/ack"
mkfifo "$LOOP_PERF_CTL" "$LOOP_PERF_ACK"
trap 'rm "$LOOP_PERF_CTL" "$LOOP_PERF_ACK"; rmdir "$pipes"' EXIT
primary='{cycles:u,instructions:u,L1-dcache-loads:u,L1-dcache-load-misses:u}'
parts='{L1-dcache-load-misses:u,l2_request_g1.rd_blk_l:u,l2_request_g1.rd_blk_x:u,l2_request_g1.change_to_x:u}'
other='{cache-references:u,cache-misses:u,dTLB-loads:u,dTLB-load-misses:u}'
probe() {
    local group=$1
    shift
    echo "case $b $* $group"
    taskset -c 4 perf stat -vv -D -1 --control="fifo:$LOOP_PERF_CTL,$LOOP_PERF_ACK" -x ';' -e "$group" -- "$exe" "$@"
}
for b in 1 2 3; do
    for n in 255 256 257; do
        for x in ijk jik ikj kij jki kji; do
            for group in "$primary" "$parts" "$other"; do
                probe "$group" 256 "$n" 256 --counter "$x" 8
            done
        done
    done
    for x in ikj kij; do
        probe "$primary" 4 256 4096 --counter "$x" 32
        probe "$primary" 4096 256 4 --counter "$x" 32
    done
    for x in jki kji ikj; do
        for c in 1 2 4; do probe "$primary" 256 256 256 --counter "$x" "$c"; done
    done
done > "$out/perf.txt" 2>&1
