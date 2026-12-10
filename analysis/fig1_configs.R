# ============================================================
# Fig 1B — the modelled configurations, drawn from the model's own geometry
#
# Coordinates follow setup-funnel-params / draw-funnel / setup-kill-zone in
# collective-herd-movement.nlogox (and SI Table S2): gate (+/-10, -50); arms to
# (+/-100, -50 + depth) with depth 0 / 75 / 125; neck walls (+/-10, -50) to
# (+/-10, -75); capture zone radius 10 at y = -61.5 (no neck) or -86.5 (neck,
# and baseline). Domain -100..100; the herd is driven from the top.
#
# Output: analysis/figs/fig1_configs.pdf
# Run from the model repo root:  Rscript analysis/fig1_configs.R
# ============================================================

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
})

out_dir <- "analysis/figs"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

configs <- data.frame(
  name  = c("Baseline", "Straight walls", "Shallow funnel", "Steep funnel",
            "Straight walls + neck", "Shallow funnel + neck", "Steep funnel + neck"),
  depth = c(NA, 0, 75, 125, 0, 75, 125),
  neck  = c(TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE)
)
configs$name <- factor(configs$name, levels = configs$name)

walls <- do.call(rbind, lapply(seq_len(nrow(configs)), function(i) {
  cf <- configs[i, ]
  if (is.na(cf$depth)) return(NULL)
  w <- data.frame(name = cf$name,
                  x = c(-10, 10), y = c(-50, -50),
                  xend = c(-100, 100), yend = c(-50 + cf$depth, -50 + cf$depth))
  if (cf$neck) w <- rbind(w, data.frame(name = cf$name, x = c(-10, 10), y = c(-50, -50),
                                        xend = c(-10, 10), yend = c(-75, -75)))
  w
}))

circle <- function(name, yc, r = 10, n = 60) {
  a <- seq(0, 2 * pi, length.out = n)
  data.frame(name = name, x = r * cos(a), y = yc + r * sin(a))
}
zones <- do.call(rbind, lapply(seq_len(nrow(configs)), function(i)
  circle(configs$name[i], ifelse(configs$neck[i], -86.5, -61.5))))

p <- ggplot() +
  geom_rect(data = data.frame(name = configs$name), aes(xmin = -100, xmax = 100, ymin = -100, ymax = 100),
            fill = NA, colour = "grey60", linewidth = 0.25) +
  geom_polygon(data = zones, aes(x, y, group = name), fill = "grey75", colour = NA) +
  geom_segment(data = walls, aes(x = x, y = y, xend = xend, yend = yend),
               linewidth = 0.6, lineend = "round") +
  annotate("segment", x = 0, xend = 0, y = 95, yend = 70,
           arrow = arrow(length = unit(1.2, "mm"), type = "closed"), linewidth = 0.25, colour = "grey40") +
  facet_wrap(~name, ncol = 4, drop = FALSE) +
  coord_equal(xlim = c(-100, 100), ylim = c(-100, 100), expand = FALSE) +
  theme_bw(base_size = 7) +
  theme(panel.grid = element_blank(), panel.border = element_blank(),
        axis.title = element_blank(), axis.text = element_blank(), axis.ticks = element_blank(),
        strip.background = element_blank(),
        strip.text = element_text(size = 6.5, margin = margin(b = 2)),
        panel.spacing = unit(2.5, "mm"),
        plot.margin = margin(2, 2, 2, 2))

ggsave(file.path(out_dir, "fig1_configs.pdf"), p, width = 110, height = 62, units = "mm")
cat("wrote", file.path(out_dir, "fig1_configs.pdf"), "\n")
