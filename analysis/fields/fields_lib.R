# Copied from ~/Developer/Netlogo/Flock/Sim1/Vis.R (2026-10-26) for the JCAA revision.
# Changes: no setwd(); legend labels use the paper's terminology (excitation, not panic);
# plot_flow() added (lighter streamlines: arrowheads for direction, shading for visit density).
# Aggregation and all computations are unchanged.

# ============================================================
# NetLogo Flock maps — command-style workflow
# Commands:
#   read_data()        -> loads + aggregates all csvs into .n1$df
#   plot_visits()      -> visits raster (+ walls)
#   plot_field()       -> streamlines (linewidth = panic)
#   plot_panic()       -> panic raster (+ walls)
#   plot_panic_front() -> |∇ panic| (+ walls)
#   plot_speed_sd()    -> local SD of speed from mean field (+ walls)
#   plot_divergence()  -> divergence (− = compression, + = spreading)
#   save_pdf(p, "x.pdf")
#
# Notes:
#   - Do NOT use object name df for data, it clashes with stats::df().
#   - All plot_* functions default to .n1$df produced by read_data().
# ============================================================

# (setwd removed; the driver script sets the working directory per configuration)

# ---- packages ----
library(ggplot2)
library(dplyr)
library(readr)
library(metR)
library(purrr)
library(tidyr)
library(terra)   # focal()
library(ggforce) # (kept, but we only use label by default)

library(rstatix)
library(dplyr)

# ---- global container (keeps things tidy) ----
.n1 <- new.env(parent = emptyenv())

# ---- shared constants / style ----
.n1$grid_lim <- 100
.n1$start_x0 <- 0
.n1$start_y0 <- 65
.n1$start_r  <- 25  # kept for convenience, not drawn by default
.n1$wall_c   <-  "#4A4A4A"
.n1$capture_c <- "#F0F0F0" 


theme_house <- function() {
  theme(
    panel.background = element_rect(fill = "white", colour = "black", linewidth = 0.6),
    panel.border     = element_rect(colour = "black", fill = NA, linewidth = 0.6),
    plot.background  = element_rect(fill = "white", colour = NA),

    # grids & axes
    panel.grid  = element_blank(),
    axis.title  = element_blank(),

    # IMPORTANT: asymmetric plot margin (extra space on the right)
    plot.margin = margin(t = 5, r = 14, b = 5, l = 5, unit = "pt"),

    # legend
    legend.direction = "vertical",
    legend.title = element_text(size = 9),
    legend.text  = element_text(size = 8),
    legend.background = element_blank(),
    legend.position      = c(0.98, 0.10),
    legend.justification = c(1, 0),
    legend.box.just      = "right",
    legend.key = element_blank()
  )
}

layer_start_label <- function(label = "herd start position",
                             x = .n1$start_x0,
                             y = .n1$start_y0,
                             size = 2.8,
                             colour = "black") {
  annotate("text", x = x, y = y, label = label, size = size, colour = colour)
}

coord_world <- function() {
  coord_equal(
    xlim = c(-.n1$grid_lim, .n1$grid_lim),
    ylim = c(-.n1$grid_lim, .n1$grid_lim),
    expand = FALSE
  )
}

save_pdf <- function(p, filename, w_mm = 180, h_mm = 180) {
  ggsave(
    filename = filename,
    plot = p,
    device = cairo_pdf,
    width = w_mm,
    height = h_mm,
    units = "mm"
  )
}


# ============================================================
# 1) READ + AGGREGATE (ROBUST + SMOOTH: trimmed mean everywhere)
#    + CAPTURE ZONE SUPPORT
# ============================================================
read_data <- function(pattern = "\\.csv$",
                      grid_lim = 100,
                      min_visits = 20,
                      trim = 0.20,
                      min_panic_runs = 5,
                      panic_eps = 0) {

  .n1$grid_lim <- grid_lim

  files <- list.files(pattern = pattern, full.names = TRUE)
  if (length(files) == 0) stop("read_data(): no csv files found", call. = FALSE)

  # robust, smooth aggregator
  tmean <- function(x) {
    x <- x[is.finite(x)]
    if (length(x) == 0) return(NA_real_)
    mean(x, trim = trim)
  }

  # ---- 1) read each csv as one run (keep run id) ----
  runs <- files %>%
    set_names() %>%
    purrr::map_dfr(~ readr::read_csv(.x, show_col_types = FALSE), .id = "run_id") %>%
    mutate(
      px           = as.integer(px),
      py           = as.integer(py),
      wall         = as.logical(wall),
      capture_zone = as.logical(capture_zone),   # <-- NEW
      visits       = as.numeric(visits),
      panic_sum    = as.numeric(panic_sum),
      fx           = as.numeric(fx),
      fy           = as.numeric(fy)
    ) %>%
    mutate(
      # per-run means, masked by support
      panic_mean_run = dplyr::if_else(visits >= min_visits, panic_sum / visits, NA_real_),
      fx_run         = dplyr::if_else(visits >= min_visits, fx, NA_real_),
      fy_run         = dplyr::if_else(visits >= min_visits, fy, NA_real_)
    )

  .n1$runs <- runs

  # ---- 2) aggregate across runs at each patch ----
  dat <- runs %>%
    group_by(px, py) %>%
    summarise(
      wall         = any(wall),
      capture_zone = any(capture_zone),          # <-- NEW (should be identical across runs)

      # typical occupancy (smooth + robust)
      visits = tmean(visits),

      # typical flow (smooth + robust)
      fx = tmean(fx_run),
      fy = tmean(fy_run),

      # panic: frequency + conditional intensity + combined effect
      panic_freq = mean(is.finite(panic_mean_run) & panic_mean_run > panic_eps, na.rm = TRUE),

      panic_int = {
        v <- panic_mean_run[is.finite(panic_mean_run) & panic_mean_run > panic_eps]
        if (length(v) >= min_panic_runs) tmean(v) else NA_real_
      },

      .groups = "drop"
    ) %>%
    mutate(
      panic_effect = panic_freq * panic_int,

      # keep compatibility with existing plots:
      panic_mean = dplyr::if_else(is.finite(panic_effect), panic_effect, 0),

      # reconstruct panic_sum so older code (panic_sum / visits) stays coherent-ish
      panic_sum  = dplyr::if_else(is.finite(panic_mean) & is.finite(visits), panic_mean * visits, 0),

      flow_mag = sqrt(fx^2 + fy^2),
      flow_dir = atan2(fy, fx),

      # final NA cleanup
      visits = dplyr::if_else(is.finite(visits), visits, 0),
      fx     = dplyr::if_else(is.finite(fx), fx, 0),
      fy     = dplyr::if_else(is.finite(fy), fy, 0)
    )

  .n1$df <- dat
  invisible(dat)
}


# ============================================================
# 2) PLOTS
# ============================================================
plot_visits <- function(dat = .n1$df,
                        min_visits = 1,
                        cap_q = 0.95,
                        palette = "turbo",
                        show_capture_zone = TRUE) {

  if (is.null(dat)) stop("plot_visits(): run read_data() first", call. = FALSE)

  cap <- quantile(dat$visits[dat$visits >= min_visits], cap_q, na.rm = TRUE)
  d2  <- dat %>% mutate(visits_plot = pmin(visits, cap))

  p <- ggplot(d2, aes(px, py)) +
    geom_raster(aes(fill = visits_plot), na.rm = TRUE)

  if (show_capture_zone &&
      "capture_zone" %in% names(d2) &&
      any(d2$capture_zone & !d2$wall, na.rm = TRUE)) {

    p <- p + geom_tile(
      data = d2 %>% filter(capture_zone, !wall),
      fill = .n1$capture_c
    )
  }

  p +
    geom_tile(data = d2 %>% filter(wall), fill = .n1$wall_c) +
    scale_fill_viridis_c(
      option = palette,
      limits = c(min_visits, cap),
      name = "Visits",
      na.value = "white"
    ) +
    coord_world() +
    theme_house()
}

plot_panic <- function(dat = .n1$df,
                       min_visits = 1,
                       low_q = 0.05,
                       palette = "magma",
                       direction = -1) {

  if (is.null(dat))
    stop("plot_panic(): run read_data() first", call. = FALSE)

  low_cap <- quantile(
    dat$panic_mean[dat$visits >= min_visits],
    low_q,
    na.rm = TRUE
  )

  d2 <- dat %>%
    mutate(
      panic_plot = case_when(
        visits < min_visits ~ NA_real_,
        TRUE ~ pmax(panic_mean, low_cap)
      )
    )

  ggplot(d2, aes(px, py)) +

    ## panic field
    geom_raster(aes(fill = panic_plot)) +

    ## capture zone (draw first so walls sit on top)
    geom_tile(
      data = d2 %>% filter(capture_zone),
      fill = .n1$capture_c
    ) +

    ## walls
    geom_tile(
      data = d2 %>% filter(wall),
      fill = .n1$wall_c
    ) +

    scale_fill_viridis_c(
      option = palette,
      direction = direction,
      begin = 0.05,
      end = 0.95,
      na.value = "white",
      name = "Mean excitation"
    ) +

    coord_world() +
    theme_house()
}

plot_field <- function(dat = .n1$df,
                       linewidth_range = c(0.003, 0.30),
                       L = 30, res = 0.15, n = 70,
                       wall_fill = .n1$wall_c,
                       keep = 0.65,
                       seed = 42,
                       visits_q = 0.30,
                       alpha = 0.15,
                       smooth = TRUE,
                       smooth_n = 50) {

  if (is.null(dat)) stop("plot_field(): run read_data() first", call. = FALSE)

  required <- c("px","py","wall","capture_zone","fx","fy","panic_mean","visits")
  missing  <- setdiff(required, names(dat))
  if (length(missing) > 0) {
    stop("plot_field(): dat is missing columns: ", paste(missing, collapse = ", "), call. = FALSE)
  }

  # --- prep field grid (no walls) ---
  d2 <- dat %>%
    mutate(wall = as.logical(wall),
           capture_zone = as.logical(capture_zone)) %>%
    filter(!wall) %>%
    mutate(
      panic_w  = sqrt(panic_mean),
      flow_mag = sqrt(fx^2 + fy^2),
      fx = if_else(is.finite(fx) & is.finite(fy) & flow_mag > 0, fx, 0),
      fy = if_else(is.finite(fx) & is.finite(fy) & flow_mag > 0, fy, 0),
      visits = if_else(is.finite(visits), visits, 0)
    ) %>%
    transmute(px = as.integer(px), py = as.integer(py),
              fx, fy, panic_w, visits)

  grid <- expand_grid(
    px = -(.n1$grid_lim):(.n1$grid_lim),
    py = -(.n1$grid_lim):(.n1$grid_lim)
  ) %>%
    left_join(d2, by = c("px", "py")) %>%
    mutate(
      fx      = replace_na(fx, 0),
      fy      = replace_na(fy, 0),
      panic_w = replace_na(panic_w, 0),
      visits  = replace_na(visits, 0)
    )

  # --- build streamlines from velocity field ---
  p_tmp <- ggplot(grid, aes(px, py)) +
    metR::stat_streamline(aes(dx = fx, dy = fy), L = L, res = res, n = n, na.rm = TRUE)

  sl <- ggplot_build(p_tmp)$data[[1]]

  # --- attach weights to streamline vertices ---
  grid_key <- grid %>% transmute(px, py, panic_w, visits)

  sl2 <- sl %>%
    mutate(px = as.integer(round(x)), py = as.integer(round(y))) %>%
    left_join(grid_key, by = c("px", "py")) %>%
    mutate(
      visits  = replace_na(visits, 0),
      panic_w = replace_na(panic_w, 0)
    ) %>%
    filter(visits >= quantile(visits, visits_q, na.rm = TRUE))

  # --- subsample streamline groups for legibility ---
  if (!is.null(keep) && keep < 1) {
    set.seed(seed)
    gids <- unique(sl2$group)
    keep_n <- max(1, ceiling(length(gids) * keep))
    keep_g <- sample(gids, keep_n)
    sl2 <- sl2 %>% filter(group %in% keep_g)
  }

  # --- smoothing (optional) while keeping panic_w ---
  smooth_streamlines <- function(df, n = 200) {
    df %>%
      group_by(group) %>%
      filter(n() >= 4) %>%
      summarise(
        x = list(spline(seq_along(x), x, n = n)$y),
        y = list(spline(seq_along(y), y, n = n)$y),
        panic_w = list(spline(seq_along(panic_w), panic_w, n = n)$y),
        .groups = "drop"
      ) %>%
      tidyr::unnest(c(x, y, panic_w))
  }

  sl_plot <- if (isTRUE(smooth)) smooth_streamlines(sl2, n = smooth_n) else sl2

  # --- plot ---
  ggplot(sl_plot, aes(x, y, group = group)) +

    # capture zone first
    geom_tile(
      data = dat %>% filter(capture_zone),
      aes(px, py),
      inherit.aes = FALSE,
      fill = .n1$capture_c
    ) +

    # walls on top
    geom_tile(
      data = dat %>% filter(wall),
      aes(px, py),
      inherit.aes = FALSE,
      fill = wall_fill
    ) +

    # streamlines
    geom_path(
      aes(linewidth = panic_w),
      alpha = alpha,
      lineend = "round",
      linejoin = "round"
    ) +

    scale_linewidth(range = linewidth_range, guide = "none") +
    coord_world() +
    theme_house()
}

plot_panic_front <- function(dat = .n1$df,
                             min_visits = 1,
                             low_q = 0.05,
                             cap_q = 0.95,
                             eps_q = 0.05,
                             palette = "inferno") {
  if (is.null(dat)) stop("plot_panic_front(): run read_data() first", call. = FALSE)

  low_cap <- quantile(dat$panic_mean[dat$visits >= min_visits], low_q, na.rm = TRUE)

  d2 <- dat %>%
    mutate(
      panic_plot = case_when(
        visits < min_visits ~ NA_real_,
        TRUE ~ pmax(panic_mean, low_cap)
      )
    )

  grid <- expand_grid(
    px = -(.n1$grid_lim):(.n1$grid_lim),
    py = -(.n1$grid_lim):(.n1$grid_lim)
  ) %>%
    left_join(
      d2 %>% transmute(px = as.integer(px), py = as.integer(py),
                       wall = as.logical(wall), panic_plot),
      by = c("px", "py")
    ) %>%
    mutate(wall = replace_na(wall, FALSE)) %>%
    arrange(py, px)

  front <- grid %>%
    group_by(py) %>%
    arrange(px, .by_group = TRUE) %>%
    mutate(dpdx = (lead(panic_plot) - lag(panic_plot)) / 2) %>%
    ungroup() %>%
    group_by(px) %>%
    arrange(py, .by_group = TRUE) %>%
    mutate(dpdy = (lead(panic_plot) - lag(panic_plot)) / 2) %>%
    ungroup() %>%
    mutate(
      panic_front = sqrt(dpdx^2 + dpdy^2),
      panic_front = if_else(is.finite(panic_front) & !wall, panic_front, NA_real_)
    )

  front_cap <- quantile(front$panic_front, cap_q, na.rm = TRUE)
  front <- front %>% mutate(panic_front_plot = pmin(panic_front, front_cap))

  # blank near-zero (no front)
  eps <- quantile(front$panic_front, eps_q, na.rm = TRUE)
  front <- front %>% mutate(
    panic_front_plot = if_else(panic_front_plot <= eps, NA_real_, panic_front_plot)
  )

  ggplot(front, aes(px, py)) +
    geom_raster(aes(fill = panic_front_plot)) +
    geom_tile(data = front %>% filter(wall), fill = .n1$wall_c) +
    scale_fill_gradientn(
  colours = c("white", "#ffb3b3", "#8b0000"),
  na.value = "white",
  name = "Excitation gradient\n(|grad excitation|)",
  oob = scales::squish
  ) +
    coord_world() +
    theme_house() +
     theme( 
      #legend.position = c(0.90, 0.18) 
    # legend.position = c(0.86, 0.18)
      #legend.position = c(0.90, 0.84)
      )

}


plot_speed_sd <- function(dat = .n1$df,
                          win = 3,
                          min_visits = 1,
                          cap_q = 0.95,
                          palette = "turbo") {
  if (is.null(dat)) stop("plot_speed_sd(): run read_data() first", call. = FALSE)
  stopifnot(win %% 2 == 1)

  required <- c("px","py","wall","visits","fx","fy")
  missing  <- setdiff(required, names(dat))
  if (length(missing) > 0) {
    stop("plot_speed_sd(): dat is missing columns: ", paste(missing, collapse = ", "), call. = FALSE)
  }

  d2 <- dat %>%
    mutate(
      wall   = as.logical(wall),
      capture_zone = as.logical(capture_zone),
      visits = as.numeric(visits),
      fx     = as.numeric(fx),
      fy     = as.numeric(fy),
      fxm = if_else(visits >= min_visits, fx, NA_real_),
      fym = if_else(visits >= min_visits, fy, NA_real_),
      speed_mean = sqrt(fxm^2 + fym^2)
    )

  grid <- expand_grid(
    px = -(.n1$grid_lim):(.n1$grid_lim),
    py = -(.n1$grid_lim):(.n1$grid_lim)
  ) %>%
    left_join(d2 %>% transmute(px = as.integer(px), py = as.integer(py), speed_mean),
              by = c("px","py")) %>%
    arrange(py, px)

  r <- terra::rast(grid %>% select(px, py, speed_mean), type = "xyz", crs = NA)
  names(r) <- "speed_mean"

  wmat <- matrix(1, nrow = win, ncol = win)
  r_sd <- terra::focal(r, w = wmat, fun = sd, na.policy = "omit", fillvalue = NA)

  tmp <- as.data.frame(r_sd, xy = TRUE, na.rm = FALSE)
  val_col <- setdiff(names(tmp), c("x","y"))[1]

  sd_df <- tmp %>%
    rename(px = x, py = y) %>%
    mutate(px = as.integer(round(px)), py = as.integer(round(py))) %>%
    rename(speed_sd = all_of(val_col))

  cap_sd <- quantile(sd_df$speed_sd, cap_q, na.rm = TRUE)
  sd_df <- sd_df %>% mutate(speed_sd_plot = pmin(speed_sd, cap_sd))

 ggplot(sd_df, aes(px, py)) +
  geom_raster(aes(fill = speed_sd_plot)) +

  geom_tile(data = d2 %>% filter(capture_zone), fill = .n1$capture_c) +
  geom_tile(data = d2 %>% filter(wall),         fill = .n1$wall_c) +

scale_fill_gradientn(
  colors = c("white", "#ffd6b3", "#a63603"),
  values = c(0, 0.75, 1),   # push contrast to the top
  trans  = "sqrt",
  oob = scales::squish,
  na.value = "white",
  name = "Speed variance\n(local SD)"
) +
  coord_world() +
  theme_house()
}

plot_divergence <- function(dat = .n1$df,
                            min_visits = 5,
                            cap_q = 0.94,
                            wall_fill = .n1$wall_c) {
  if (is.null(dat)) stop("plot_divergence(): run read_data() first", call. = FALSE)

  d2 <- dat %>%
    mutate(
      wall = as.logical(wall),
      capture_zone = as.logical(capture_zone),
      fxm = if_else(visits >= min_visits, as.numeric(fx), NA_real_),
      fym = if_else(visits >= min_visits, as.numeric(fy), NA_real_)
    )

  grid <- expand_grid(
    px = -(.n1$grid_lim):(.n1$grid_lim),
    py = -(.n1$grid_lim):(.n1$grid_lim)
  ) %>%
    left_join(
      d2 %>% transmute(px = as.integer(px), py = as.integer(py), wall, fxm, fym),
      by = c("px","py")
    ) %>%
    mutate(wall = replace_na(wall, FALSE)) %>%
    arrange(py, px)

  div_df <- grid %>%
    group_by(py) %>%
    arrange(px, .by_group = TRUE) %>%
    mutate(dfx_dx = (lead(fxm) - lag(fxm)) / 2) %>%
    ungroup() %>%
    group_by(px) %>%
    arrange(py, .by_group = TRUE) %>%
    mutate(dfy_dy = (lead(fym) - lag(fym)) / 2) %>%
    ungroup() %>%
    mutate(
      div = dfx_dx + dfy_dy,
      div = if_else(is.finite(div) & !wall, div, NA_real_)
    )

  cap_abs <- quantile(abs(div_df$div), cap_q, na.rm = TRUE)
  div_df <- div_df %>%
    mutate(div_plot = pmax(pmin(div, cap_abs), -cap_abs))

  ggplot(div_df, aes(px, py)) +
    geom_tile(aes(fill = div_plot), na.rm = TRUE) +

    ## capture zone first
    geom_tile(data = d2 %>% filter(capture_zone), fill = .n1$capture_c) +

    ## walls on top
    geom_tile(data = d2 %>% filter(wall), fill = wall_fill) +

    scale_fill_gradient2(
      midpoint = 0,
      limits = c(-cap_abs, cap_abs),
      na.value = "white",
      oob = scales::squish,
      name = "Flow divergence\n(compression ↔ expansion)"
    ) +
    coord_world() +
    theme_house() +
    theme(
      # legend.position = c(0.86, 0.18)
      legend.position = c(0.86, 0.84)
   )
}

# ============================================================
# 3) ONE-LINER WORKFLOW EXAMPLE
# ============================================================
# 
# rm(list = ls())
# source("Vis.R")
# read_data()
# p1 <- plot_visits();        print(p1); save_pdf(p1, "visits.pdf")
# p2 <- plot_field();         print(p2); save_pdf(p2, "field.pdf")
# p3 <- plot_panic();         print(p3); save_pdf(p3, "panic.pdf")
# p4 <- plot_speed_sd(win=3); print(p4); save_pdf(p4, "speed_sd.pdf")
# p5 <- plot_divergence();    print(p5); save_pdf(p5, "divergence.pdf")
# p6 <- plot_panic_front();    print(p6);     save_pdf(p6, "panicfront.pdf")


# ------------------------------------------------------------
# Parse NetLogo BehaviorSpace "Spreadsheet version 2.0"
# that is saved as a 2-column CSV with comma payloads
# ------------------------------------------------------------

# ============================================================
# Reconstruct BehaviorSpace Spreadsheet 2.0 into wide matrix
# ============================================================
.bs_reconstruct_matrix <- function(file) {

  raw <- suppressWarnings(
    read_csv(file, col_names = FALSE, show_col_types = FALSE)
  )

  x1 <- raw[[1]]
  x2 <- raw[[2]]

  parts <- strsplit(ifelse(is.na(x2), "", x2), ",", fixed = TRUE)
  rows  <- Map(function(a, b) c(as.character(a), b), x1, parts)

  max_len <- max(lengths(rows))
  mat <- lapply(rows, function(r) c(r, rep("", max_len - length(r))))
  mat <- do.call(rbind, mat)

  as_tibble(mat, .name_repair = ~ paste0("V", seq_along(.x)))
}

# ============================================================
# Minimal per-run stats with YOUR declared structure
# - tick data start row 24
# - run i uses columns (2+2*(i-1)) for ticks, (3+2*(i-1)) for killed

# (BehaviorSpace report functions and script code from Vis.R omitted)

# ============================================================
# plot_flow(): lighter streamline rendering (added for the JCAA revision)
#   Same streamlines as plot_field() (metR::stat_streamline on the aggregated
#   movement field), but: constant thin lines, an arrowhead at the end of each
#   streamline for direction, and grey shading by visit density (log scale)
#   for frequency. Excitation is not encoded here (it has its own panels).
# ============================================================
plot_flow <- function(dat = .n1$df,
                      L = 30, res = 0.15, n = 70,
                      keep = 0.18, seed = 42, visits_q = 0.30,
                      smooth_n = 50, linewidth = 0.3) {
  d2 <- dat %>%
    mutate(wall = as.logical(wall)) %>%
    filter(!wall) %>%
    mutate(flow_mag = sqrt(fx^2 + fy^2),
           fx = if_else(is.finite(fx) & is.finite(fy) & flow_mag > 0, fx, 0),
           fy = if_else(is.finite(fx) & is.finite(fy) & flow_mag > 0, fy, 0),
           visits = if_else(is.finite(visits), visits, 0)) %>%
    transmute(px = as.integer(px), py = as.integer(py), fx, fy, visits)
  grid <- expand_grid(px = -(.n1$grid_lim):(.n1$grid_lim), py = -(.n1$grid_lim):(.n1$grid_lim)) %>%
    left_join(d2, by = c("px", "py")) %>%
    mutate(fx = replace_na(fx, 0), fy = replace_na(fy, 0), visits = replace_na(visits, 0))
  sl <- ggplot_build(ggplot(grid, aes(px, py)) +
          metR::stat_streamline(aes(dx = fx, dy = fy), L = L, res = res, n = n, na.rm = TRUE))$data[[1]]
  sl2 <- sl %>%
    mutate(px = as.integer(round(x)), py = as.integer(round(y))) %>%
    left_join(grid %>% select(px, py, visits), by = c("px", "py")) %>%
    mutate(visits = replace_na(visits, 0)) %>%
    filter(visits >= quantile(visits, visits_q, na.rm = TRUE))
  set.seed(seed)
  gids <- unique(sl2$group)
  sl2 <- sl2 %>% filter(group %in% sample(gids, max(1, ceiling(length(gids) * keep))))
  sl_plot <- sl2 %>%
    group_by(group) %>% filter(n() >= 4) %>%
    summarise(x = list(spline(seq_along(x), x, n = smooth_n)$y),
              y = list(spline(seq_along(y), y, n = smooth_n)$y),
              v = list(spline(seq_along(visits), visits, n = smooth_n)$y), .groups = "drop") %>%
    tidyr::unnest(c(x, y, v)) %>%
    mutate(v = pmax(v, 1))
  ggplot(sl_plot, aes(x, y, group = group)) +
    geom_tile(data = dat %>% filter(capture_zone), aes(px, py), inherit.aes = FALSE, fill = .n1$capture_c) +
    geom_tile(data = dat %>% filter(wall), aes(px, py), inherit.aes = FALSE, fill = .n1$wall_c) +
    geom_path(aes(colour = v), linewidth = linewidth, lineend = "round", linejoin = "round",
              arrow = arrow(length = unit(1.6, "mm"), type = "open", angle = 25)) +
    scale_colour_gradient(low = "grey85", high = "black", trans = "log10", name = "Visits") +
    coord_world() +
    theme_house()
}
