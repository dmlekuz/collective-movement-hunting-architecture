# ============================================================
# Fig 1A — schematic of the simulation domain (steep funnel with neck)
#
# Geometry and start conditions follow collective-herd-movement.nlogox:
# domain -100..100; gate (+/-10, -50); steep arms to (+/-100, 75); neck walls to
# (+/-10, -75); capture zone radius 10 at (0, -86.5); herd start area radius 25
# centred at y = 62.5, its centre shifted at random between runs within
# x = -62.5..62.5; drivers start in a band 3-10 patches above the herd area.
#
# Output: analysis/figs/fig1_schematic.pdf
# Run from the model repo root:  Rscript analysis/fig1_schematic.R
# ============================================================

suppressPackageStartupMessages(library(ggplot2))

out_dir <- "analysis/figs"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

circ <- function(xc, yc, r, n = 90) {
  a <- seq(0, 2 * pi, length.out = n)
  data.frame(x = xc + r * cos(a), y = yc + r * sin(a))
}
walls <- data.frame(x = c(-10, 10, -10, 10), y = c(-50, -50, -50, -50),
                    xend = c(-100, 100, -10, 10), yend = c(75, 75, -75, -75))
herd    <- circ(0, 62.5, 25)
zone    <- circ(0, -86.5, 10)
drivers <- data.frame(x = seq(-37.5, 37.5, length.out = 6), y = 93)
lab <- function(x, y, s, hjust = 0.5, size = 2.3, ...) annotate("text", x = x, y = y, label = s, size = size, hjust = hjust, ...)

p <- ggplot() +
  annotate("rect", xmin = -100, xmax = 100, ymin = -100, ymax = 100, fill = NA, colour = "grey60", linewidth = 0.25) +
  geom_polygon(data = herd, aes(x, y), fill = "grey92", colour = "grey55", linewidth = 0.25, linetype = "22") +
  annotate("segment", x = -22, xend = 22, y = 54, yend = 54, colour = "grey45", linewidth = 0.25,
           arrow = arrow(length = unit(1, "mm"), ends = "both", type = "closed")) +
  lab(0, 66, "herd start area") +
  lab(0, 46.5, "position varies", colour = "grey40", size = 1.9) +
  geom_point(data = drivers, aes(x, y), size = 1.1) +
  lab(44, 93, "drivers", hjust = 0) +
  annotate("segment", x = -91, xend = -91, y = 97, yend = 79, linewidth = 0.3,
           arrow = arrow(length = unit(1.2, "mm"), type = "closed")) +
  lab(-87, 88, "drive", hjust = 0) +
  geom_polygon(data = zone, aes(x, y), fill = "grey70") +
  geom_segment(data = walls, aes(x = x, y = y, xend = xend, yend = yend), linewidth = 0.7, lineend = "round") +
  lab(-44, 12, "guiding wall", angle = -54.2) +
  lab(-14, -64, "neck", hjust = 1) +
  lab(14, -47, "gate", hjust = 0) +
  lab(14, -88, "capture zone", hjust = 0) +
  coord_equal(xlim = c(-100, 100), ylim = c(-100, 100), expand = FALSE) +
  theme_void(base_size = 7) +
  theme(plot.margin = margin(1, 1, 1, 1))

ggsave(file.path(out_dir, "fig1_schematic.pdf"), p, width = 58, height = 58, units = "mm")
cat("wrote", file.path(out_dir, "fig1_schematic.pdf"), "\n")
