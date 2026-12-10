# JCAA round 2: vision sweep, 100-run reruns, convergence check (pre-registered 2026-11-27, before any run)

Model: `collective-herd-movement.nlogox`, branch `instrumentation`, at tag `review-r2` (commit ebf5ee1).
The only change planned is in the UI: the `vision` slider max goes from 25 to 40, so that 35 is allowed. No procedure changes.
The round-1 results are frozen in `frozen/r2_submitted_2026-11-27.tar.gz`.
Reviews and triage: `paper/RESPONSE_STATUS_R2.md` (R1.5, R1.6).

## Aim
- **T1 (R1.5).** Do the paper's main capture results hold when perceptual range (`vision`) varies far more widely than the ±30 % tested so far (5–35 patches)?
- **T2 (R1.6).** Replace every 25-run experiment with 100 runs. Do the stated conclusions survive?
- **T3 (R1.6).** Are 100 runs per cell enough to stabilise the mean outcome? And were 25 enough?

## Fixed settings (all tests)
- Reference parameterisation: SI Table S1 (population 500, align 8.5, cohere 7.5, separate 4.25, min-separation 1.5, wall-turn 35, contagion 0.15, solid walls off, `export-patches?` off).
- Each run has its own seed, as before (no common random numbers).
- All runs are **fresh**: 100 new runs, not 75 appended to the old 25.
- Outcome: `killed-count` (animals captured, of 500). Secondary: `wall-crossings`, `exited-crossed`.
- Every run is kept. Nothing is excluded after seeing results.
- Runs that crash or fail to terminate are reported and rerun with new seeds.

## T1: vision sweep
- `vision` ∈ {5, 10, 15, 20, 25, 35}; geometry ∈ {straight, steep, steep-neck}; 100 runs per cell.
- **Variant A (primary):** wall-sensing range fixed at 7.5 patches. This is done through `wall-radius-factor` = 7.5 / vision (1.5, 0.75, 0.5, 0.375, 0.3, 0.2142857…), one BehaviorSpace experiment per vision value. It varies only inter-animal perception, which is what R1 asks about.
- **Variant B (secondary):** reference coupling, `wall-radius-factor` = 0.5 (wall range 2.5–17.5).
- Total 2 × 6 × 3 × 100 = 3,600 runs.

**Criterion (variant A):**
- **Primary claim P1:** convergent funnel (steep) captures more than straight walls. Test: one-sided Mann–Whitney U at each vision value, Benjamini–Hochberg across the 6 values, α = 0.05.
- **Secondary claim P2:** the neck adds capture (steep-neck > steep). Same test.

**Verdict:**
- P1 "robust" if it holds at all 6 values.
- "Robust within a range" if it holds over a contiguous range that includes 10–20. The paper then states that range.
- **"Problem"** if it fails at 10 or 20. This goes to the author before any text is written.
- P2 is reported as the set of vision values at which it holds. No verdict threshold.

Variant B is reported in the SI alongside, with the same tests, and no separate verdict.

## T2: 100-run reruns
Same designs as the round-1 experiments, `repetitions` 25 → 100.

| experiment | design | runs |
|---|---|---|
| `sensitivity` | 27 cells × straight/steep | 5,400 |
| `permeability-sweep` | 27 cells | 2,700 |
| `population-sensitivity` | N 50/250/500/1000 × straight/steep | 800 |
| `coupling-sensitivity` | 9 cells × straight/steep | 1,800 |

The 100-run data **replace** the 25-run data in all SI figures, tables and main-text numbers, whatever they show.

**Stated conclusions re-evaluated** (each verdict: holds / changes):
- C1 (sensitivity): in the steep funnel, the least favourable cell's median capture rate exceeds the most favourable straight-wall cell's.
- C2 (sensitivity): the largest steep-funnel losses come at wall turn 25 combined with vision 11.
- C3 (permeability): the steep funnel keeps capture near its reference except at the weakest wall setting. Straight walls are the most sensitive.
- C4 (population, SI §Herd size): (a) steep > straight at every herd size (Mann–Whitney, all p < 0.001); (b) no steep-funnel run captures < 5 % at any herd size; (c) herd size has no significant effect on straight-wall capture (Kruskal–Wallis, α = 0.05); (d) steep-funnel capture declines with herd size (Kruskal–Wallis significant, α = 0.05).
- C5 (coupling): steep-funnel capture depends mainly on alignment, straight-wall capture mainly on cohesion.

Any conclusion that changes is reported in the letter and the text is corrected. Ranges quoted in the text (e.g. "0.46–0.74") are updated without comment.

## T3: convergence
For each 100-run cell of `configurations-diagnostics` (7 geometries, existing round-1 data) and of T1 variant A:
- Compute the cumulative mean and the cumulative coefficient of variation of `killed-count` for n = 1…100, over 500 random orderings of the runs (Lee et al. 2015; Janssen 2020, ch. 11; both references still to verify).
- Tolerance: ±5 % of the 100-run mean, or ±10 animals (2 % of the herd), whichever is larger.
- **n\*** = the smallest n from which the 95 % band of the cumulative mean stays within the tolerance up to n = 100.

**Verdict:**
- "100 adequate" if n\* ≤ 100 in every cell.
- If n\* is undefined (band never settles) in any cell, that cell is rerun with 300 runs and reported.
- Also report the share of cells with n\* ≤ 25. This answers whether the old 25-run experiments were adequate.

## Declared caveats
- `vision` 35 is outside the original slider range. The value is set by BehaviorSpace. Before the batch, a setup-only check confirms that the model reads it (this is not a results check).
- In variant A at vision 5, wall range (7.5) exceeds flockmate range (5). That is intended: walls stay as before.
- The tolerance in T3 is a convention chosen now. Lee et al. give no universal threshold.
- T1 and T3 share the variant-A runs.
- Mann–Whitney on 100 vs 100 runs is very sensitive. P1 is about direction, and effect sizes (difference in medians) are always reported.

## What happens next
- **T1 robust:** one sentence in Methods 2.4, plus an SI section and figure (capture vs vision by geometry, A and B).
- **T1 robust within a range:** as above, with the range stated in Results and limitations.
- **T1 problem:** stop and discuss with the author.
- **T2 holds:** swap the data and update numbers.
- **T2 changes:** the corrected statements are disclosed in the letter.
- **T3:** a convergence figure in the SI, and one sentence in Methods ("100 runs per cell; the mean stabilises within ±5 % by n = …").

## Amendment 1 (2026-11-27, declared before any result was seen)
The first batch was started at 06:27 and stopped at 06:32 on the author's request, because the computer was needed during the day. The partial `vision-A-5` table (about 70 runs) was moved unread to `frozen/aborted_2026-11-27/` and will not be used. The full batch is rerun overnight with `run_r2_overnight.sh`. Design and criteria are unchanged.

## Amendment 2 (2026-11-28, declared before any result was seen)
The overnight batch started at 21:40 on 27 Nov. Eight experiments finished with rc=0: `vision-A-5` … `vision-A-35`, `vision-B` and `sensitivity-r100`. These tables stay in `results/` and have not been read. The batch was stopped at 06:33 on 28 Nov on the author's request, during `permeability-sweep-r100`. That partial table was moved unread to `frozen/aborted_2026-11-28/` and will not be used. The remaining three experiments (`permeability-sweep-r100`, `population-sensitivity-r100`, `coupling-sensitivity-r100`) are run in full on the evening of 28 Nov with `run_r2_rest.sh`. Design and criteria are unchanged.
