#!/bin/zsh
# Remaining round-2 experiments after the stop on 2026-11-28 (Amendment 2 in analysis/r2/PREREGISTRATION.md).
# Start in the evening:  ./run_r2_rest.sh   (keeps the Mac awake; lid open, on power)
cd "${0:A:h}"
caffeinate -i ./run_batches.sh permeability-sweep-r100 population-sensitivity-r100 coupling-sensitivity-r100 >> results/progress.log 2>&1
