# ============================================================
# Fig 2 — captures per run for the seven configurations (100 runs each),
# plus the capture statistics reported in the paper (Results 3.1, SI S3).
#
# Captures are read from the BehaviorSpace "[final]" row of the original
# result files (~/Developer/Netlogo/Flock/Sim1/reports/<cfg>.csv, read-only).
# The submitted figure and statistics took the maximum of each run's
# time series as parsed by Vis.R, whose parser truncated every run at the
# length of the first run in the file; 30 of 700 runs were undercounted
# (by up to 48 animals). Plot code otherwise as in Vis.R kill_sucess_graph().
#
# Output: analysis/figs/Fig2_capture.pdf (180 x 180 mm), statistics to stdout
# Run from the model repo root:  Rscript analysis/fig2_capture.R
# ============================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(rstatix)
})

reports_dir <- file.path(Sys.getenv("HOME"), "Developer/Netlogo/Flock/Sim1/reports")
out_dir <- "analysis/figs"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

scenario_levels <- c("baseline", "straight", "straight_neck", "shallow",
                     "shallow_neck", "steep", "steep_neck")
scenario_labels <- c(
  baseline       = "Baseline (no guidance)",
  straight       = "Straight walls",
  straight_neck  = "Straight walls + neck",
  shallow        = "Shallow funnel",
  shallow_neck   = "Shallow funnel + neck",
  steep          = "Steep funnel",
  steep_neck     = "Steep funnel + neck"
)

# "[final]" row: run columns alternate [step], killed-count
final_captures <- function(cfg) {
  lines <- readLines(file.path(reports_dir, paste0(cfg, ".csv")))
  row <- lines[startsWith(lines, "\"[final]\"")]
  v <- as.numeric(gsub("\"", "", strsplit(row, ",", fixed = TRUE)[[1]][-1]))
  data.frame(scenario = cfg, run = seq_len(length(v) / 2), killed_final = v[c(FALSE, TRUE)])
}

all_stats <- bind_rows(lapply(scenario_levels, final_captures)) %>%
  mutate(scenario = factor(scenario, levels = scenario_levels))
print(count(all_stats, scenario))
print(all_stats %>% group_by(scenario) %>% summarise(median = median(killed_final)))

bp <- ggplot(all_stats, aes(x = scenario, y = killed_final)) +
  geom_boxplot(outlier.shape = NA) +
  coord_flip() +
  scale_x_discrete(labels = scenario_labels) +
  labs(x = NULL, y = "Captures per run")

ggsave(file.path(out_dir, "Fig2_capture.pdf"), bp, device = cairo_pdf,
       width = 180, height = 180, units = "mm")

print(kruskal.test(killed_final ~ scenario, data = all_stats))
pw <- pairwise.wilcox.test(all_stats$killed_final, all_stats$scenario, p.adjust.method = "BH")
print(format(pw$p.value, digits = 3))
print(all_stats %>%
  filter(scenario %in% c("baseline", "shallow", "steep", "steep_neck")) %>% droplevels() %>%
  wilcox_effsize(killed_final ~ scenario,
                 comparisons = list(c("baseline", "shallow"), c("baseline", "steep"), c("steep", "steep_neck")),
                 effectsize = "rank_biserial"))
cat("wrote", file.path(out_dir, "Fig2_capture.pdf"), "\n")
