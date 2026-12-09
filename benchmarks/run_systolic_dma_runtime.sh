#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 && $# -ne 4 ]]; then
    echo "usage: bash $0 SYSTOLIC_REPO NEW_OUTPUT_DIRECTORY [HOST_CPU WORKER_CPU]" >&2
    exit 2
fi
systolic=$(cd -- "$1" && pwd)
output=$(realpath -m -- "$2")
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
baseline="$root/experiments/systolic_host_overlap/dma"
fixture="$root/experiments/systolic_dma_runtime"
threaded="$root/experiments/systolic_dma_threaded"
revision=9c24d03398d3e3f6eed955d33322ce842708e984
case "$output/" in
    "$systolic/"*) echo "output must be outside the Systolic checkout" >&2; exit 2 ;;
esac
mkdir -- "$output"
isolated=$(mktemp -d)
trap 'rm -rf -- "$isolated"' EXIT

git -C "$systolic" -c core.autocrlf=false archive "$revision" | tar -xf - -C "$isolated"
git -C "$isolated" apply --check "$baseline/dma-comparison.patch"
git -C "$isolated" apply "$baseline/dma-comparison.patch"
git -C "$isolated" apply --check "$fixture/runtime_harness.patch"
git -C "$isolated" apply "$fixture/runtime_harness.patch"
git -C "$isolated" apply --check "$threaded/worker_harness.patch"
git -C "$isolated" apply "$threaded/worker_harness.patch"
git -C "$systolic" rev-parse "$revision" > "$output/systolic_revision.txt"
verilator --version > "$output/verilator_version.txt"

cd "$isolated"
if ! bash scripts/run_v2_dma_rtl.sh >"$output/native_rtl.log" 2>&1; then
    tail -100 "$output/native_rtl.log" >&2
    exit 1
fi
sed -i "s|$isolated|<ISOLATED>|g" "$output/native_rtl.log"
for scenario in 0 1 2; do
    grep -q "PASS scenario $scenario:" "$output/native_rtl.log"
done

if ! verilator --cc --exe --build --assert -Wall -j 4 -DRUNTIME_COMPARISON \
    --top-module tb_systolic_axi_dma_top --Mdir "$isolated/runtime_obj" \
    -CFLAGS "-std=c++17 -pthread -I$root/include -I$root/src/runtime -I$root/tests" -LDFLAGS "-pthread" \
    rtl/core/{systolic_pe,systolic_array,input_feeder,systolic_controller,systolic_array_top}.sv \
    rtl/wrapper/{axi_lite_slave,axi_dual_bank_burst_write_slave,systolic_dual_bank_device,axi_c_burst_read_slave,systolic_axi_dual_bank_burst_read_top,systolic_batch_dma,systolic_axi_dma_top}.sv \
    tb/wrapper/integration/tb_systolic_axi_dma_top.sv \
    "$root/src/runtime/systolic_dma_executor.cpp" "$root/tests/systolic_dma_executor_test.cpp" \
    "$root/tests/systolic_dma_threaded_test.cpp" "$root/benchmarks/systolic_dma_threaded_benchmark.cpp" \
    >"$output/runtime_build.log" 2>&1; then
    tail -100 "$output/runtime_build.log" >&2
    exit 1
fi

for mode in submit_wait sync busy_retry sync_timeout; do
    mkdir "$output/$mode"
    (cd "$output/$mode"; "$isolated/runtime_obj/Vtb_systolic_axi_dma_top" "$mode" \
        "$baseline/dma/c_words.csv" | tee test.log)
done
python3 "$fixture/verify.py" "$baseline/dma" "$output"


if [[ $# -eq 4 ]]; then
    mkdir "$output/worker"
    (cd "$output/worker"; timeout 30s "$isolated/runtime_obj/Vtb_systolic_axi_dma_top" worker \
        "$baseline/dma/c_words.csv" | tee test.log)
    {
        lscpu
        lscpu -e=CPU,CORE,SOCKET,ONLINE
        uname -sr
        g++ --version | head -n1
        printf 'host_cpu=%s worker_cpu=%s\n' "$3" "$4"
    } > "$output/environment.txt"
    for batch in 1 2; do
        mkdir "$output/bench_$batch"
        (cd "$output/bench_$batch"; "$isolated/runtime_obj/Vtb_systolic_axi_dma_top" benchmark \
            "$baseline/dma/c_words.csv" "$3" "$4")
    done
    python3 "$threaded/summarize.py" "$baseline/dma" "$output"
fi
