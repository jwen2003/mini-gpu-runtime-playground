#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
exe=$1
out=$2/raw
exec > "$out/perf.txt" 2>&1
if ! command -v perf; then echo "perf unavailable"; exit 0; fi
perf --version
cat /proc/sys/kernel/perf_event_paranoid
perf list --no-desc | grep -Ei 'cycles |instructions |cache-(misses|references)|L1-dcache-load|dtlb-load' || true
# User-mode per-thread counters disabled until the measured loop.
pipes=$(mktemp -d)
export LOOP_PERF_CTL="$pipes/control" LOOP_PERF_ACK="$pipes/ack"
mkfifo "$LOOP_PERF_CTL" "$LOOP_PERF_ACK"
trap 'rm "$LOOP_PERF_CTL" "$LOOP_PERF_ACK"; rmdir "$pipes"' EXIT
probe() {
    echo "case $1 $2 $3 $4 $5 $6"
    taskset -c 4 perf stat -D -1 --control="fifo:$LOOP_PERF_CTL,$LOOP_PERF_ACK" \
        -x ';' -e "$6" -- "$exe" "$1" "$2" "$3" --counter "$4" "$5"
}
if ! probe 256 256 256 ikj 1 cycles:u,instructions:u; then echo "counter unavailable"; exit 0; fi
collect() {
    for events in cycles:u,instructions:u cache-references:u,cache-misses:u \
                  L1-dcache-loads:u,L1-dcache-load-misses:u dTLB-loads:u,dTLB-load-misses:u; do
        probe "$@" "$events" || echo "failed $events"
    done
}
for n in 255 256 257; do
    for order in ijk jik ikj kij jki kji; do
        collect 256 "$n" 256 "$order" 8
    done
done
for order in ikj kij; do
    collect 1024 1024 1024 "$order" 3
    collect 4 256 4096 "$order" 32
    collect 4096 256 4 "$order" 32
done
