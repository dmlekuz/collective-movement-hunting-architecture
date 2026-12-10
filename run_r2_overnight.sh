#!/bin/zsh
# Round-2 batch (preregistered in analysis/r2/PREREGISTRATION.md). About 11-12 h on 8 cores.
# Start in the evening:  ./run_r2_overnight.sh   (keeps the Mac awake while it runs; lid must stay open)
cd "${0:A:h}"
caffeinate -i ./run_batches.sh vision-A-5 vision-A-10 vision-A-15 vision-A-20 vision-A-25 vision-A-35 vision-B \
  sensitivity-r100 permeability-sweep-r100 population-sensitivity-r100 coupling-sensitivity-r100 >> results/progress.log 2>&1
