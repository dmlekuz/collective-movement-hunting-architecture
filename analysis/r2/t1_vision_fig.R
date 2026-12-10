# SI figure for T1 (R1.5): share of the herd captured by vision, variants A and B.
# Output: paper/vision_sweep.pdf
args <- commandArgs(trailingOnly = FALSE)
here <- dirname(normalizePath(sub("^--file=", "", args[grep("^--file=", args)])))
root <- normalizePath(file.path(here, "..", ".."))
res  <- file.path(root, "results")
read_bs <- function(f) read.csv(f, skip = 6, check.names = FALSE)[, c("geometry", "vision", "killed-count")]
visions <- c(5, 10, 15, 20, 25, 35)
A <- do.call(rbind, lapply(visions, function(v) read_bs(file.path(res, sprintf("vision-A-%d.csv", v)))))
B <- read_bs(file.path(res, "vision-B.csv"))
geoms <- c("straight", "steep", "steep-neck")
cols  <- c("#9e9e9e", "#2c7fb8", "#d95f0e")
pdf(file.path(root, "paper", "vision_sweep.pdf"), width = 9, height = 3.8)
par(mfrow = c(1, 2), mar = c(3.2, 3.4, 2, 0.5), mgp = c(2, 0.5, 0), tcl = -0.25, cex = 0.8)
panel <- function(d, title) {
  d$share <- d$`killed-count` / 500
  plot(NA, xlim = c(0.5, length(visions) + 0.5), ylim = c(0, 1), xaxt = "n",
       xlab = "Perceptual range (patches)", ylab = "Share of herd captured", main = title, font.main = 1)
  axis(1, at = seq_along(visions), labels = visions)
  abline(v = which(visions == 15), col = "grey85", lty = 2)
  for (i in seq_along(visions)) for (j in seq_along(geoms)) {
    x <- d$share[d$vision == visions[i] & d$geometry == geoms[j]]
    boxplot(x, at = i + (j - 2) * 0.27, add = TRUE, boxwex = 0.24, col = cols[j],
            axes = FALSE, outcex = 0.4, outpch = 16, outcol = cols[j], lwd = 0.7)
  }
}
panel(A, "(A) Wall sensing range fixed at 7.5")
legend("topleft", legend = c("Straight walls", "Steep funnel", "Steep funnel + neck"),
       fill = cols, bty = "n", cex = 0.85)
panel(B, "(B) Wall sensing range = 0.5 x perceptual range")
invisible(dev.off())
