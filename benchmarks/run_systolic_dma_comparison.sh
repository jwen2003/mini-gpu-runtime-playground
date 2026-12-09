#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 2 ]]; then
    echo "usage: bash $0 SYSTOLIC_REPO NEW_OUTPUT_DIRECTORY" >&2
    exit 2
fi
systolic=$(cd -- "$1" && pwd)
output=$(realpath -m -- "$2")
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
fixture="$root/experiments/systolic_host_overlap/dma"
revision=9c24d03398d3e3f6eed955d33322ce842708e984
mkdir -- "$output"
isolated=$(mktemp -d)
trap 'rm -rf -- "$isolated"' EXIT
git -C "$systolic" -c core.autocrlf=false archive "$revision" | tar -xf - -C "$isolated"
git -C "$isolated" apply --check "$fixture/dma-comparison.patch"
git -C "$isolated" apply "$fixture/dma-comparison.patch"
git -C "$systolic" rev-parse "$revision" > "$output/systolic_revision.txt"
verilator --version > "$output/verilator_version.txt"
cd "$isolated"

dma_run=$(bash scripts/run_v2_dma_rtl.sh | tee "$output/dma_runner.log" | sed -n 's/^Results: //p')
mkdir "$output/dma" "$output/host"
cp -- "$dma_run"/{events.csv,c_words.csv,simulation.log} "$output/dma/"
if ! verilator --binary --timing --assert -Wall -j 4 -DHOST_COMPARISON \
    --top-module tb_systolic_axi_dma_top --Mdir "$isolated/host_obj" \
    rtl/core/{systolic_pe,systolic_array,input_feeder,systolic_controller,systolic_array_top}.sv \
    rtl/wrapper/{axi_lite_slave,axi_dual_bank_burst_write_slave,systolic_dual_bank_device,axi_c_burst_read_slave,systolic_axi_dual_bank_burst_read_top,systolic_axi_dma_top}.sv \
    "$fixture/host_overlap_master.sv" tb/wrapper/integration/tb_systolic_axi_dma_top.sv \
    >"$output/host_build.log" 2>&1; then
    tail -100 "$output/host_build.log" >&2
    exit 1
fi
(cd "$output/host"; "$isolated/host_obj/Vtb_systolic_axi_dma_top" | tee simulation.log)
python3 "$fixture/summarize.py" "$output"
