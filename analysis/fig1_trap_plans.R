# ============================================================
# Fig 1C — compact plans of archaeological traps at a common scale
#
# All traps are drawn at the same (true) scale and rotated to a common
# orientation: apex (trap end) at the bottom, mouth opening upward.
# Orientation rule: the two wall ends farthest apart define the mouth; the
# point farthest from the line through them is the apex. `rot_override` corrects
# individual traps where the rule picks the wrong axis.
#
# Inputs : paper/fig1_sources/kras/pasti.shp (Kras traps, EPSG:3794)
#          paper/fig1_sources/globalkites/fig1_tracing.gpkg, layer traced_walls
#          (kites traced from satellite imagery; locations: Globalkites, CC BY 4.0)
# Output : analysis/figs/fig1_trap_plans.pdf / .png
# Run from the model repo root:  Rscript analysis/fig1_trap_plans.R
# ============================================================

suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
  library(ggplot2)
})

out_dir <- "analysis/figs"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

exclude      <- c("KZ333", "AM67")   # incompletely traced (see REVISION_LOG, 2026-10-02)
rot_override <- c(JD173 = -90)       # manual corrections (degrees) where the automatic rule fails
row_width    <- 3800                 # m; traps are packed into rows of at most this width
gap          <- 120                  # m between traps
bar          <- 500                  # scale bar (m)

# ---- read: Kras traps (group lines < 300 m apart) ---------------------------------
kras <- st_read("paper/fig1_sources/kras/pasti.shp", quiet = TRUE)
kras$row <- seq_len(nrow(kras))
kras$trap <- cutree(hclust(as.dist(st_distance(kras)), method = "single"), h = 300)
kid <- tapply(kras$id, kras$trap, function(x) paste(unique(na.omit(x)), collapse = "/"))
kras$label  <- sprintf("K%02d", as.integer(kid[as.character(kras$trap)]))
# K01: drop the discontinuous northern approach wall (rows 3, 4) and the small v east of the trap (row 21)
kras <- kras[!kras$row %in% c(3, 4, 21), ]
kras$region <- "Kras (SI)"

# ---- read: traced kites, each in its own UTM zone --------------------------------------
kites <- st_read("paper/fig1_sources/globalkites/fig1_tracing.gpkg", "traced_walls", quiet = TRUE) |>
  filter(!kite_id %in% exclude)
kites$label  <- sub("^V_", "", kites$kite_id)
kites$region <- c(AB = "Arabia (SA)", JD = "Jordan", KZ = "Kazakhstan")[substr(kites$label, 1, 2)]

to_df <- function(x) {
  xy <- st_coordinates(x)
  data.frame(x = xy[, "X"], y = xy[, "Y"], line = xy[, "L1"])
}
trap_list <- c(
  lapply(split(kras, kras$label), function(t) list(label = t$label[1], region = t$region[1], d = to_df(t))),
  lapply(split(kites, kites$label), function(t) {
    c0 <- st_coordinates(st_centroid(st_union(t)))
    utm <- 32600 + floor((c0[1] + 180) / 6) + 1
    list(label = t$label[1], region = t$region[1], d = to_df(st_transform(t, utm)))
  })
)

# ---- orient: apex down, mouth up ---------------------------------------------------------
orient <- function(tr) {
  d <- tr$d
  ends <- d |> group_by(line) |> slice(c(1, n())) |> ungroup()
  D <- as.matrix(dist(ends[, c("x", "y")]))
  ij <- which(D == max(D), arr.ind = TRUE)[1, ]
  m1 <- unlist(ends[ij[1], c("x", "y")]); m2 <- unlist(ends[ij[2], c("x", "y")])
  mouth <- (m1 + m2) / 2
  # apex = point farthest from the line through the two mouth ends (works for wide and narrow angles)
  perp <- abs((m2[1] - m1[1]) * (m1[2] - d$y) - (m1[1] - d$x) * (m2[2] - m1[2])) / sqrt(sum((m2 - m1)^2))
  apex <- d[which.max(perp), c("x", "y")]
  theta <- pi / 2 - atan2(mouth[2] - apex$y, mouth[1] - apex$x)      # rotate axis to +y
  if (tr$label %in% names(rot_override)) theta <- theta + rot_override[[tr$label]] * pi / 180
  x0 <- d$x - apex$x; y0 <- d$y - apex$y
  tr$d$x <- x0 * cos(theta) - y0 * sin(theta)
  tr$d$y <- x0 * sin(theta) + y0 * cos(theta)
  tr$d$x <- tr$d$x - min(tr$d$x); tr$d$y <- tr$d$y - min(tr$d$y)  # lower-left at origin
  tr$w <- max(tr$d$x); tr$h <- max(tr$d$y)
  tr
}
traps <- lapply(trap_list, orient)
traps <- traps[order(sapply(traps, `[[`, "h"), decreasing = TRUE)]   # big first

# ---- pack into rows (true scale), bottoms aligned within a row ----------------------------
x_cur <- 0; row <- 1; rows <- list()
for (i in seq_along(traps)) {
  if (x_cur > 0 && x_cur + traps[[i]]$w > row_width) { row <- row + 1; x_cur <- 0 }
  traps[[i]]$row <- row; traps[[i]]$x_off <- x_cur
  x_cur <- x_cur + traps[[i]]$w + gap
}
row_h <- tapply(sapply(traps, `[[`, "h"), sapply(traps, `[[`, "row"), max)
label_space <- 160
# baseline of each row: rows stacked top to bottom (row 1 on top)
n_rows <- length(row_h)
row_y <- sapply(seq_len(n_rows), function(r) sum(row_h[seq_len(n_rows) > r] + label_space))

plans <- bind_rows(lapply(traps, function(t) {
  data.frame(X = t$d$x + t$x_off, Y = t$d$y + row_y[t$row], line = t$d$line, trap = t$label)
}))
labs_df <- bind_rows(lapply(traps, function(t)
  data.frame(X = t$x_off + t$w / 2, Y = row_y[t$row] - 60, label = t$label)))

total_w <- max(plans$X); total_h <- max(plans$Y)
p <- ggplot(plans, aes(X, Y, group = interaction(trap, line))) +
  geom_path(linewidth = 0.55, lineend = "round") +
  geom_text(data = labs_df, aes(X, Y, label = label), inherit.aes = FALSE, size = 2.2, vjust = 1) +
  annotate("segment", x = total_w - bar, xend = total_w, y = total_h + 40, yend = total_h + 40, linewidth = 0.8) +
  annotate("text", x = total_w - bar / 2, y = total_h + 40, label = paste(bar, "m"), vjust = -0.6, size = 2.4) +
  coord_equal(clip = "off") +
  theme_void() +
  theme(plot.margin = margin(3, 3, 3, 3, "mm"))

w_mm <- 170; h_mm <- w_mm * (total_h + 250) / total_w
ggsave(file.path(out_dir, "fig1_trap_plans.pdf"), p, width = w_mm, height = h_mm, units = "mm", device = cairo_pdf)
ggsave(file.path(out_dir, "fig1_trap_plans.png"), p, width = w_mm, height = h_mm, units = "mm", dpi = 300)
cat(sprintf("traps: %d in %d rows; figure %.0f x %.0f mm\n", length(traps), max(row), w_mm, h_mm))
print(data.frame(trap = sapply(traps, `[[`, "label"), w = round(sapply(traps, `[[`, "w")),
                 h = round(sapply(traps, `[[`, "h")), row = sapply(traps, `[[`, "row")))
