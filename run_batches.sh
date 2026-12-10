#!/bin/zsh
# Run all revision experiments headless; tables go to results/.
# Usage: ./run_batches.sh [experiment ...]   (default: all, in priority order)
MODEL="${0:A:h}/collective-herd-movement.nlogox"
OUT="${0:A:h}/results"
NL="/Applications/NetLogo 7.0.3"
mkdir -p "$OUT"
exps=("$@")
(( ${#exps} )) || exps=(configurations-diagnostics permeability-sweep sensitivity population-sensitivity solid-wall-control)
cd "$NL" || exit 1   # NetLogo_Console must be started from its own folder
for e in $exps; do
  echo "$(date '+%F %T') start $e"
  ./NetLogo_Console --headless --model "$MODEL" --experiment "$e" --table "$OUT/$e.csv" > "$OUT/$e.log" 2>&1
  echo "$(date '+%F %T') done  $e (rc=$?, $(( $(wc -l < "$OUT/$e.csv") - 7 )) runs)"
done
