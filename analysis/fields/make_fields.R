# ============================================================
# Regenerates the field figures (main Figs 3-5, SI Figs S12-S18) from the
# aggregated patch output of the original simulations.
#
# Data (read-only): ~/Developer/Netlogo/Flock/Sim1/<configuration>/*.csv
#   (one patch-field CSV per run, exported by the model at the end of each run)
# Output: analysis/figs/fields/<configuration>/{visits,excitation,speedsd,
#         gradient,field,flow}.pdf
# Run from the model repo root:  Rscript analysis/fields/make_fields.R
# ============================================================
repo <- getwd()
sim1 <- path.expand("~/Developer/Netlogo/Flock/Sim1")
suppressWarnings(suppressPackageStartupMessages(source(file.path(repo, "analysis/fields/fields_lib.R"))))

configs <- c("baseline", "straight", "shallow", "steep", "straight_neck", "shallow_neck", "steep_neck")
args <- commandArgs(trailingOnly = TRUE)
if (length(args)) configs <- intersect(configs, args)

for (cfg in configs) {
  out <- file.path(repo, "analysis/figs/fields", cfg)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  setwd(file.path(sim1, cfg))
  read_data()
  setwd(repo)
  save_pdf(plot_visits(),            file.path(out, "visits.pdf"),     150, 150)
  save_pdf(plot_panic(),             file.path(out, "excitation.pdf"), 150, 150)
  save_pdf(plot_speed_sd(win = 3),   file.path(out, "speedsd.pdf"),    150, 150)
  save_pdf(plot_panic_front(),       file.path(out, "gradient.pdf"),   150, 150)
  save_pdf(plot_field(linewidth_range = c(0.1, 0.50), keep = 0.25, alpha = 0.65),
           file.path(out, "field.pdf"), 150, 150)
  save_pdf(plot_flow(),              file.path(out, "flow.pdf"),       150, 150)
  cat(cfg, "done\n")
}
