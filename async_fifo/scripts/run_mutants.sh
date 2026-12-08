#!/usr/bin/env bash
cd "$(dirname "$0")/.." || exit 1

printf "%-34s %-8s\n" "design" "sim"
printf "%-34s %-8s\n" "------" "---"

for f in rtl/async_fifo.sv mutants/mut*.sv; do
    name=$(basename "$f" .sv)
    if iverilog -g2012 -o "sim/tb_$name.vvp" "$f" sim/tb_async_fifo.sv 2>/dev/null; then
        if vvp "sim/tb_$name.vvp" | grep -q "ALL TESTS PASSED"; then sim="missed"; else sim="CAUGHT"; fi
    else
        sim="ERROR"
    fi
    printf "%-34s %-8s\n" "$name" "$sim"
done