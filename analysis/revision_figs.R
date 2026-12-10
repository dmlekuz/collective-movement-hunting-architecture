# ============================================================
# Figures for the JCAA revision (wall permeability diagnostics)
# Visual language follows the submitted figures:
#   - Fig 5 (RunsRep): ggplot default theme, horizontal layout, same configuration labels
#   - SI sensitivity heatmaps (sens.R): theme_bw, geom_tile + "%+.2f" labels,
#     diverging #2c7bb6 / white / #d7191c, facets in one row, 10 x 3.5 in
# Run from the repo root:  Rscript analysis/revision_figs.R
# ============================================================

suppressPackageStartupMessages(library(tidyverse))

res_dir <- "results"
out_dir <- "analysis/figs"
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# BehaviorSpace table output: 6 header lines before the column names
read_bs <- function(name) {
  read_csv(file.path(res_dir, paste0(name, ".csv")), skip = 6, show_col_types = FALSE) %>%
    rename_with(~ str_replace_all(.x, "[\\[\\]]", "") %>% str_replace_all("[- ?]", "_"))
}

geom_labels <- c(
  "baseline"      = "Baseline (no guidance)",
  "straight"      = "Straight walls",
  "straight-neck" = "Straight walls + neck",
  "shallow"       = "Shallow funnel",
  "shallow-neck"  = "Shallow funnel + neck",
  "steep"         = "Steep funnel",
  "steep-neck"    = "Steep funnel + neck"
)

pop <- 500

# ------------------------------------------------------------
# Fig 6: fate of animals per configuration (published parameterisation)
# ------------------------------------------------------------
cfg <- read_bs("configurations-diagnostics")

fates <- cfg %>%
  filter(geometry != "baseline") %>%
  group_by(geometry) %>%
  summarise(
    `Captured`                  = mean(captured_clean),
    `Captured after crossing`   = mean(captured_crossed),
    `Escaped after crossing`    = mean(exited_crossed),
    `Escaped around walls`      = mean(exited_clean),
    .groups = "drop"
  ) %>%
  pivot_longer(-geometry, names_to = "fate", values_to = "n") %>%
  mutate(
    geometry = factor(geom_labels[geometry], levels = geom_labels),
    fate = factor(fate, levels = c("Escaped around walls", "Escaped after crossing",
                                   "Captured after crossing", "Captured"))
  )

fig6 <- ggplot(fates, aes(x = geometry, y = n / pop, fill = fate)) +
  geom_col(width = 0.6, colour = "grey20", linewidth = 0.3) +
  coord_flip() +
  scale_y_continuous(labels = scales::percent, expand = expansion(mult = c(0, 0.02))) +
  scale_fill_manual(
    values = c(
      "Escaped around walls"    = "white",
      "Escaped after crossing"  = "#d7191c",
      "Captured after crossing" = "#fdae61",
      "Captured"                = "#2c7bb6"
    ),
    name = NULL
  ) +
  labs(x = NULL, y = "Share of herd (mean over 100 runs)") +
  theme(legend.position = "bottom") +
  guides(fill = guide_legend(reverse = TRUE, nrow = 2))

ggsave(file.path(out_dir, "Fig6.pdf"), fig6, width = 7, height = 4.2)

# crossings per run (companion numbers for text / table)
cfg %>%
  filter(geometry != "baseline") %>%
  group_by(geometry) %>%
  summarise(
    runs_with_crossing = mean(wall_crossings > 0),
    crossings_median = median(wall_crossings),
    crossings_q1 = quantile(wall_crossings, 0.25),
    crossings_q3 = quantile(wall_crossings, 0.75),
    share_escapes_crossed = sum(exited_crossed) / sum(exited_crossed + exited_clean),
    share_captures_crossed = sum(captured_crossed) / sum(killed_count),
    mean_excitement_at_capture = sum(capture_excitement_sum) / sum(killed_count),
    max_occupancy = max(max_occupancy),
    .groups = "drop"
  ) %>%
  write_csv(file.path(out_dir, "table_crossings.csv"))

# ------------------------------------------------------------
# SI: permeability sweep (sens.R style)
# ------------------------------------------------------------
sw <- read_bs("permeability-sweep-r100") %>%
  mutate(sensing_range = round(vision * wall_radius_factor, 2))

sw_cell <- sw %>%
  group_by(geometry, wall_turn, sensing_range) %>%
  summarise(
    med = median(killed_count / pop),
    cross = median(wall_crossings),
    .groups = "drop"
  ) %>%
  # reference = published setting from the 100-run configurations experiment (as in Fig 5)
  left_join(
    cfg %>% group_by(geometry) %>% summarise(ref = median(killed_count / pop), .groups = "drop"),
    by = "geometry"
  ) %>%
  mutate(delta_med = med - ref,
         published = wall_turn == 35 & sensing_range == 7.5) %>%
  mutate(
    geometry       = factor(geom_labels[geometry], levels = geom_labels[c("straight", "shallow", "steep")]),
    wall_turn      = factor(wall_turn, levels = sort(unique(wall_turn))),
    sensing_range  = factor(sensing_range, levels = sort(unique(sensing_range)))
  )

p_cap <- ggplot(sw_cell, aes(x = wall_turn, y = sensing_range, fill = delta_med)) +
  geom_tile() +
  geom_tile(data = filter(sw_cell, published), fill = NA, colour = "black", linewidth = 0.8) +
  geom_text(aes(label = sprintf("%+.2f", delta_med)), size = 3) +
  facet_wrap(~ geometry, nrow = 1) +
  scale_fill_gradient2(
    low = "#2c7bb6", mid = "white", high = "#d7191c", midpoint = 0,
    name = "Capture success\nvs published\nsetting"
  ) +
  labs(x = "Wall-following strength (max turn, degrees)", y = "Wall sensing range (patches)") +
  theme_bw()

p_cross <- ggplot(sw_cell, aes(x = wall_turn, y = sensing_range, fill = cross)) +
  geom_tile() +
  geom_tile(data = filter(sw_cell, published), fill = NA, colour = "black", linewidth = 0.8) +
  geom_text(aes(label = sprintf("%.0f", cross), colour = cross > 350), size = 3, show.legend = FALSE) +
  scale_colour_manual(values = c(`FALSE` = "black", `TRUE` = "white")) +
  facet_wrap(~ geometry, nrow = 1) +
  scale_fill_gradientn(
    colours = c("white", "#ffb3b3", "#8b0000"),   # panic-front palette from helper.R
    name = "Wall crossings\nper run (median)"
  ) +
  labs(x = "Wall-following strength (max turn, degrees)", y = "Wall sensing range (patches)") +
  theme_bw()

ggsave(file.path(out_dir, "sweep_capture.pdf"), p_cap, width = 10, height = 3.5)
ggsave(file.path(out_dir, "sweep_crossings.pdf"), p_cross, width = 10, height = 3.5)


# ------------------------------------------------------------
# SI S2: sensitivity analysis re-run at the published parameterisation
# Same computation and styling as sens.R (Figs S1-S4), same file names
# ------------------------------------------------------------
sens <- read_bs("sensitivity-r100") %>%
  mutate(capture_rate = killed_count / population)

sens_figs <- function(geom, prefix) {
  sum_cell <- sens %>%
    filter(geometry == geom) %>%
    group_by(vision_test = vision, wall_turn_test = wall_turn, contagion_test = excitement_contagion) %>%
    summarise(
      n = n(),
      med = median(capture_rate, na.rm = TRUE),
      p_low = mean(capture_rate < 0.05, na.rm = TRUE),
      .groups = "drop"
    )
  base <- sum_cell %>% filter(contagion_test == 0.15, vision_test == 15, wall_turn_test == 35)
  sum_cell <- sum_cell %>%
    mutate(
      delta_med = med - base$med,
      delta_p_low = p_low - base$p_low,
      vision_test    = factor(vision_test, levels = sort(unique(vision_test))),
      wall_turn_test = factor(wall_turn_test, levels = sort(unique(wall_turn_test))),
      contagion_test = factor(contagion_test, levels = sort(unique(contagion_test)))
    )

  heat <- function(fill_var, legend, lim) {
    ggplot(sum_cell, aes(x = wall_turn_test, y = vision_test, fill = .data[[fill_var]])) +
      geom_tile() +
      geom_text(aes(label = sprintf("%+.2f", .data[[fill_var]])), size = 3) +
      facet_wrap(~ contagion_test, nrow = 1,
                 labeller = labeller(contagion_test = function(x) paste("Panic coupling =", x))) +
      # fixed symmetric limits so straight and steep panels are directly comparable
      scale_fill_gradient2(low = "#2c7bb6", mid = "white", high = "#d7191c", midpoint = 0,
                           limits = c(-lim, lim), name = legend) +
      labs(x = "Wall-following strength", y = "Perceptual range") +
      theme_bw()
  }
  ggsave(file.path(out_dir, paste0(prefix, "_capture.pdf")), heat("delta_med", "Capture success\nvs baseline", 0.25), width = 10, height = 3.5)
  ggsave(file.path(out_dir, paste0(prefix, "_failure.pdf")), heat("delta_p_low", "Failure risk\nvs baseline", 0.3), width = 10, height = 3.5)
  write_csv(sum_cell, file.path(out_dir, paste0("sens_", prefix, ".csv")))
}
sens_figs("straight", "straight")
sens_figs("steep", "steep")

# ------------------------------------------------------------
# SI: impermeable-wall control vs published model (Fig 5 style)
# ------------------------------------------------------------
solid <- read_bs("solid-wall-control")
cmp <- bind_rows(
  cfg   %>% filter(geometry != "baseline") %>% transmute(geometry, killed_count, walls = "Permeable (published model)"),
  solid %>% transmute(geometry, killed_count, walls = "Impermeable (control)")
) %>%
  mutate(
    geometry = factor(geom_labels[geometry], levels = geom_labels),
    walls = factor(walls, levels = c("Impermeable (control)", "Permeable (published model)"))
  )

p_solid <- ggplot(cmp, aes(x = geometry, y = killed_count, fill = walls)) +
  geom_boxplot(outlier.shape = NA, width = 0.7, position = position_dodge(0.8)) +
  coord_flip() +
  scale_fill_manual(values = c("Impermeable (control)" = "grey70", "Permeable (published model)" = "white"), name = NULL) +
  labs(x = NULL, y = "Captures per run") +
  theme(legend.position = "bottom") +
  guides(fill = guide_legend(reverse = TRUE))
ggsave(file.path(out_dir, "solid_walls.pdf"), p_solid, width = 7, height = 6)

solid %>%
  group_by(geometry) %>%
  summarise(
    captured_median = median(killed_count),
    runs_hitting_cap = mean(ticks >= 5000),
    held_at_end_median = median(count_deer),
    blocked_moves_median = median(blocked_moves),
    .groups = "drop"
  ) %>%
  write_csv(file.path(out_dir, "table_solid.csv"))

# ------------------------------------------------------------
# SI: herd-size sensitivity (Fig 5 style)
# ------------------------------------------------------------
# round 2: 100 runs per herd size (N = 50/250/500/1000), replaces the pooled 25/50-run sets
popd <- read_bs("population-sensitivity-r100") %>%
  mutate(
    capture_rate = killed_count / population,
    geometry = factor(geom_labels[geometry], levels = geom_labels[c("straight", "steep")]),
    population = factor(population, levels = sort(unique(population)))
  )

p_pop <- ggplot(popd, aes(x = population, y = capture_rate)) +
  geom_boxplot(outlier.shape = NA, width = 0.6) +
  facet_wrap(~ geometry, nrow = 1) +
  scale_y_continuous(labels = scales::percent) +
  labs(x = "Herd size (animals)", y = "Share of herd captured")
ggsave(file.path(out_dir, "population.pdf"), p_pop, width = 7, height = 3.5)


# ------------------------------------------------------------
# SI: herd coupling (alignment x cohesion) — capture and wall crossings
# ------------------------------------------------------------
if (file.exists(file.path(res_dir, "coupling-sensitivity-r100.csv"))) {
  cp <- read_bs("coupling-sensitivity-r100")
  cp_cell <- cp %>%
    group_by(geometry, max_align_turn, max_cohere_turn) %>%
    summarise(med = median(killed_count / pop), cross = median(wall_crossings),
              esc_cross = sum(exited_crossed) / pmax(1, sum(exited_crossed + exited_clean)),
              capped = mean(ticks >= 5000), .groups = "drop") %>%
    left_join(cfg %>% group_by(geometry) %>% summarise(ref = median(killed_count / pop), .groups = "drop"),
              by = "geometry") %>%
    mutate(delta_med = med - ref,
           published = max_align_turn == 8.5 & max_cohere_turn == 7.5,
           geometry = factor(geom_labels[geometry], levels = geom_labels[c("straight", "steep")]),
           max_align_turn = factor(max_align_turn), max_cohere_turn = factor(max_cohere_turn))
  write_csv(cp_cell, file.path(out_dir, "coupling_cells.csv"))

  p_cp_cap <- ggplot(cp_cell, aes(x = max_align_turn, y = max_cohere_turn, fill = delta_med)) +
    geom_tile() +
    geom_tile(data = filter(cp_cell, published), fill = NA, colour = "black", linewidth = 0.8) +
    geom_text(aes(label = sprintf("%+.2f", delta_med)), size = 3) +
    facet_wrap(~ geometry, nrow = 1) +
    scale_fill_gradient2(low = "#2c7bb6", mid = "white", high = "#d7191c", midpoint = 0,
                         name = "Capture success\nvs published\nsetting") +
    labs(x = "Alignment (max turn, degrees)", y = "Cohesion (max turn, degrees)") +
    theme_bw()
  p_cp_cross <- ggplot(cp_cell, aes(x = max_align_turn, y = max_cohere_turn, fill = cross)) +
    geom_tile() +
    geom_tile(data = filter(cp_cell, published), fill = NA, colour = "black", linewidth = 0.8) +
    geom_text(aes(label = sprintf("%.0f", cross)), size = 3) +
    facet_wrap(~ geometry, nrow = 1) +
    scale_fill_gradientn(colours = c("white", "#ffb3b3", "#8b0000"), name = "Wall crossings\nper run (median)") +
    labs(x = "Alignment (max turn, degrees)", y = "Cohesion (max turn, degrees)") +
    theme_bw()
  ggsave(file.path(out_dir, "coupling_capture.pdf"), p_cp_cap, width = 7.5, height = 3.5)
  ggsave(file.path(out_dir, "coupling_crossings.pdf"), p_cp_cross, width = 7.5, height = 3.5)
}

cat("Wrote:", list.files(out_dir), sep = "\n  ")
