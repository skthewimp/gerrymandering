# Gerrymandering in US congressional districts
#
# Same analysis as the India piece (../gerrymander_index_clipped.R,
# ../make_top12_and_states.R, ../make_exclaves.R), run on the districts of the
# 119th Congress (elected November 2024).
#
#   index_raw     = district area / convex hull area
#   index_clipped = district area / area of (convex hull ∩ state)
#
# Clipping the hull to the state means sea, the Great Lakes, other states and
# other countries don't count against a district. Because islands are handled
# by the clip, multi-piece districts are ranked too (the India piece excluded
# them; here that would drop most coastal districts).
#
# At-large states (one district = the whole state) and non-voting delegates
# (DC, territories) are left out: nobody drew those lines.
#
# Data: Census cartographic boundary files, 1:500k, clipped to the shoreline.
#   https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_cd119_500k.zip
#   https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_state_500k.zip   (names only)
#
# Outputs (this folder): us_gerrymander_index.csv, us_exclaves.csv,
#   us_1_most_gerrymandered_districts.png/.pdf
#   us_2_most_and_least_gerrymandered_states.png/.pdf
#   us_3_districts_with_exclaves.png/.pdf   (only drawn if there are 2+ exclaves)

library(sf)
library(dplyr)
library(ggplot2)
library(patchwork)

# ---- Inputs and parameters ---------------------------------------------------

# Paths are relative to the repo root: run as  Rscript us/gerrymander_us.R
us_dir   <- "us"
cd_file  <- "data/us/cb_2025_us_cd119_500k/cb_2025_us_cd119_500k.shp"
st_file  <- "data/us/cb_2025_us_state_500k/cb_2025_us_state_500k.shp"

us_crs <- 5070            # NAD83 / Conus Albers, metres (also used for Hawaii; ratios barely move)

n_districts     <- 12     # how many of the most gerrymandered to show
min_state_seats <- 10     # states with fewer districts are not ranked (same rule as India)

# Exclave rule (same as India)
max_edge_share <- 0.05    # share of a piece's outline allowed on the state outline
min_piece_km2  <- 1       # smaller pieces are treated as mapping crumbs
min_gap_m      <- 50      # pieces closer than this to the main body don't count
edge_tolerance <- 300     # metres; how close to the state outline counts as "on" it
ring_below_km2 <- 20      # small exclaves get a ring so they can be found

# ---- Look (same as the India figures) ----------------------------------------

accent     <- "#C2452D"
main_body  <- "#8C8C8C"
context_lo <- "#EFEFEF"
ink        <- "#333333"
ink_muted  <- "#777777"
font       <- "Helvetica"

theme_map <- theme_void(base_family = font) +
  theme(
    plot.background  = element_rect(fill = "white", colour = NA),
    plot.title       = element_text(size = 15, face = "bold", colour = ink,
                                    margin = margin(b = 4)),
    plot.subtitle    = element_text(size = 11, colour = ink_muted,
                                    margin = margin(b = 8)),
    plot.caption     = element_text(size = 8, colour = ink_muted, hjust = 0,
                                    margin = margin(t = 8)),
    plot.title.position   = "plot",
    plot.caption.position = "plot"
  )

theme_panel <- theme(
  plot.title    = element_text(size = 11, face = "bold", colour = ink, margin = margin(b = 1)),
  plot.subtitle = element_text(size = 9, colour = ink_muted, margin = margin(b = 4)),
  plot.margin   = margin(8, 8, 8, 8)
)

source_note <- "Source: US Census Bureau cartographic boundary files (1:500k), 119th Congress districts."

# Square frame around a shape so every small-multiple panel is the same size
square_frame <- function(shape, pad = 0.04) {
  box   <- st_bbox(shape)
  half  <- max(box["xmax"] - box["xmin"], box["ymax"] - box["ymin"]) * (0.5 + pad)
  mid_x <- (box["xmin"] + box["xmax"]) / 2
  mid_y <- (box["ymin"] + box["ymax"]) / 2
  coord_sf(crs = us_crs, datum = NA, expand = FALSE,
           xlim = c(mid_x - half, mid_x + half),
           ylim = c(mid_y - half, mid_y + half))
}

# ---- Data ---------------------------------------------------------------------

state_names <- st_read(st_file, quiet = TRUE) |>
  st_drop_geometry() |>
  select(STATEFP, state = NAME, abbr = STUSPS)

districts <- st_read(cd_file, quiet = TRUE) |>
  filter(!CD119FP %in% c("00", "98")) |>        # drop at-large seats and delegates
  left_join(state_names, by = "STATEFP") |>
  mutate(
    district_no = as.integer(CD119FP),
    district    = sprintf("%s-%02d", abbr, district_no)
  ) |>
  select(state, abbr, district, district_no) |>
  st_transform(us_crs) |>
  st_make_valid()

# Key check: one row per district
stopifnot(!anyDuplicated(districts |> pull(district)))

# State outline = union of its districts, so it stops at coast, lakes and borders
states <- districts |>
  group_by(state) |>
  summarise() |>
  st_make_valid()

# ---- Both indices --------------------------------------------------------------

districts <- districts |>
  mutate(
    n_parts   = lengths(geometry),
    area      = as.numeric(st_area(geometry)),
    hull      = st_convex_hull(geometry),
    hull_area = as.numeric(st_area(hull))
  )

state_of_district <- st_geometry(states)[match(districts |> pull(state), states |> pull(state))]

clipped_hulls <- mapply(st_intersection, districts |> pull(hull), state_of_district,
                        SIMPLIFY = FALSE) |>
  st_sfc(crs = us_crs)

districts <- districts |>
  mutate(
    index_raw     = area / hull_area,
    index_clipped = area / as.numeric(st_area(clipped_hulls))
  )

index_table <- districts |>
  st_drop_geometry() |>
  select(state, district, n_parts, index_raw, index_clipped) |>
  arrange(index_clipped)

write.csv(index_table, file.path(us_dir, "us_gerrymander_index.csv"), row.names = FALSE)

national_avg <- index_table |>
  summarise(avg = mean(index_clipped)) |>
  pull(avg)

# ---- Figure 1: the 12 most gerrymandered districts ------------------------------

most_gerrymandered <- districts |>
  arrange(index_clipped) |>
  slice_head(n = n_districts)

make_district_panel <- function(rank) {
  this_d       <- most_gerrymandered |> slice(rank)
  this_state   <- states |> filter(state == this_d |> pull(state)) |> st_geometry()
  this_hull    <- st_convex_hull(st_geometry(this_d))
  clipped_hull <- st_intersection(this_hull, this_state)

  ggplot() +
    geom_sf(data = clipped_hull, fill = context_lo, colour = ink,
            linewidth = 0.3, linetype = "22") +
    geom_sf(data = this_d, fill = accent, colour = NA) +
    # State outline only where it cuts this hull
    geom_sf(data = st_intersection(st_boundary(this_state), this_hull),
            colour = ink_muted, linewidth = 0.4) +
    square_frame(this_hull) +
    labs(
      title    = sprintf("%d. %s", rank, this_d |> pull(district)),
      subtitle = sprintf("%s, fills %s", this_d |> pull(state),
                         scales::percent(this_d |> pull(index_clipped), accuracy = 1))
    ) +
    theme_map + theme_panel
}

fig_districts <- wrap_plots(lapply(seq_len(n_districts), make_district_panel), ncol = 4) +
  plot_annotation(
    title    = "America's most gerrymandered districts fill less than half the land around them",
    subtitle = sprintf(paste0("Red: the district. Dashed: the tightest convex shape around it, cut at the state border or coast (solid line).\n",
                              "The average district fills %s"),
                       scales::percent(national_avg, accuracy = 1)),
    caption  = paste(source_note, "At-large states and delegates excluded. Each map is on its own scale."),
    theme    = theme_map + theme(plot.margin = margin(14, 14, 10, 14))
  )

ggsave(file.path(us_dir, "us_1_most_gerrymandered_districts.pdf"), fig_districts,
       width = 11, height = 10.5, device = pdf)
ggsave(file.path(us_dir, "us_1_most_gerrymandered_districts.png"), fig_districts,
       width = 11, height = 10.5, dpi = 200, device = ragg::agg_png)

# ---- Figure 2: two most and two least gerrymandered states ----------------------

state_ranking <- index_table |>
  group_by(state) |>
  summarise(avg_index = mean(index_clipped), seats = n()) |>
  filter(seats >= min_state_seats) |>
  arrange(avg_index)

states_to_show <- bind_rows(
  state_ranking |> slice_head(n = 2) |> mutate(group = "Most gerrymandered"),
  state_ranking |> slice_tail(n = 2) |> mutate(group = "Least gerrymandered")
)

index_limits <- districts |>
  filter(state %in% (states_to_show |> pull(state))) |>
  pull(index_clipped) |>
  range()

make_state_panel <- function(state_name) {
  this_state <- districts |> filter(state == state_name)
  this_row   <- states_to_show |> filter(state == state_name)

  ggplot(this_state) +
    geom_sf(aes(fill = index_clipped), colour = "white", linewidth = 0.25) +
    scale_fill_gradient(
      low = accent, high = "#F3E3DF",
      limits = index_limits,
      labels = scales::label_percent(accuracy = 1),
      name   = "Share of convex hull (cut at state border or coast) filled"
    ) +
    square_frame(this_state, pad = 0.01) +
    labs(
      title    = state_name,
      subtitle = sprintf("%s: average district fills %s",
                         this_row |> pull(group),
                         scales::percent(this_row |> pull(avg_index), accuracy = 1))
    ) +
    theme_map + theme_panel
}

fig_states <- wrap_plots(lapply(states_to_show |> pull(state), make_state_panel),
                         ncol = 2, guides = "collect") +
  plot_annotation(
    title    = sprintf("%s and %s have the most oddly shaped districts,\n%s and %s the least",
                       states_to_show$state[1], states_to_show$state[2],
                       states_to_show$state[4], states_to_show$state[3]),
    subtitle = "Each district shaded by how much of its convex hull it fills. Darker = odder",
    caption  = paste(source_note,
                     sprintf("States with fewer than %d districts are not ranked.", min_state_seats)),
    theme    = theme_map + theme(plot.margin = margin(14, 14, 10, 14))
  ) &
  theme(
    legend.position       = "bottom",
    legend.title          = element_text(size = 9, colour = ink_muted, family = font),
    legend.text           = element_text(size = 8, colour = ink_muted, family = font),
    legend.title.position = "top",
    legend.key.width      = unit(1.6, "cm"),
    legend.key.height     = unit(0.25, "cm")
  )

ggsave(file.path(us_dir, "us_2_most_and_least_gerrymandered_states.pdf"), fig_states,
       width = 9, height = 10, device = pdf)
ggsave(file.path(us_dir, "us_2_most_and_least_gerrymandered_states.png"), fig_states,
       width = 9, height = 10, dpi = 200, device = ragg::agg_png)

# ---- Exclaves: pieces stranded inside other districts of the same state ---------

state_edges <- states |>
  st_boundary() |>
  st_buffer(edge_tolerance)

pieces <- districts |>
  select(state, district) |>
  st_cast("MULTIPOLYGON", warn = FALSE) |>
  st_cast("POLYGON", warn = FALSE) |>
  mutate(area_km2 = as.numeric(st_area(geometry)) / 1e6) |>
  group_by(district) |>
  mutate(is_main = area_km2 == max(area_km2)) |>
  ungroup()

main_pieces <- pieces |> filter(is_main)
candidates  <- pieces |> filter(!is_main, area_km2 >= min_piece_km2)

candidate_outlines <- st_boundary(st_geometry(candidates))
own_state_edge     <- st_geometry(state_edges)[match(candidates |> pull(state), states |> pull(state))]
own_main           <- st_geometry(main_pieces)[match(candidates |> pull(district), main_pieces |> pull(district))]

edge_length <- mapply(
  function(outline, edge) sum(as.numeric(st_length(st_intersection(st_sfc(outline, crs = us_crs),
                                                                    st_sfc(edge, crs = us_crs))))),
  candidate_outlines, own_state_edge
)

gap_m <- mapply(
  function(piece, main) as.numeric(st_distance(st_sfc(piece, crs = us_crs), st_sfc(main, crs = us_crs))),
  st_geometry(candidates), own_main
)

exclaves <- candidates |>
  mutate(
    edge_share = edge_length / as.numeric(st_length(candidate_outlines)),
    gap_m      = gap_m
  ) |>
  filter(edge_share < max_edge_share, gap_m >= min_gap_m) |>
  arrange(desc(area_km2))

write.csv(exclaves |> st_drop_geometry() |> select(state, district, area_km2, gap_m, edge_share),
          file.path(us_dir, "us_exclaves.csv"), row.names = FALSE)

# ---- Figure 3: districts with exclaves ----------------------------------------------
# Drawn only when there are at least two: one speck doesn't make a chart, and
# us_exclaves.csv lists it either way.

make_exclave_panel <- function(i) {
  this_exclave <- exclaves |> slice(i)
  this_d       <- districts |> filter(district == this_exclave |> pull(district))
  ring_size    <- if (this_exclave |> pull(area_km2) < ring_below_km2) 7 else NA

  ggplot() +
    geom_sf(data = districts |> filter(state == this_exclave |> pull(state)),
            fill = context_lo, colour = "white", linewidth = 0.3) +
    geom_sf(data = this_d, fill = main_body, colour = NA) +
    geom_sf(data = this_exclave, fill = accent, colour = NA) +
    geom_sf(data = st_point_on_surface(st_geometry(this_exclave)), shape = 21,
            size = ring_size, stroke = 0.7, colour = accent, fill = NA) +
    square_frame(this_d, pad = 0.1) +
    labs(
      title    = this_exclave |> pull(district),
      subtitle = sprintf("%s · %s sq km, %s km away",
                         this_exclave |> pull(state),
                         scales::comma(this_exclave |> pull(area_km2), accuracy = 1),
                         scales::number(this_exclave |> pull(gap_m) / 1000, accuracy = 0.1))
    ) +
    theme_map + theme_panel
}

n_exclaves <- nrow(exclaves)

if (n_exclaves >= 2) {
  n_cols <- min(4, n_exclaves)

  fig_exclaves <- wrap_plots(lapply(seq_len(n_exclaves), make_exclave_panel), ncol = n_cols) +
    plot_annotation(
      title    = sprintf("%d US congressional districts have a piece stranded inside other districts", n_exclaves),
      subtitle = "Red: the exclave (ringed when small). Grey: the rest of the district. No coast, border or island explains the split",
      caption  = paste(source_note,
                       "Excludes islands, pieces cut off by a state border, pieces under 1 sq km and pieces touching the main body."),
      theme    = theme_map + theme(plot.margin = margin(14, 14, 10, 14))
    )

  fig_height <- 2.7 * ceiling(n_exclaves / n_cols) + 1.3
  fig_width  <- 2.75 * n_cols

  ggsave(file.path(us_dir, "us_3_districts_with_exclaves.pdf"), fig_exclaves,
         width = max(fig_width, 8), height = fig_height, device = pdf)
  ggsave(file.path(us_dir, "us_3_districts_with_exclaves.png"), fig_exclaves,
         width = max(fig_width, 8), height = fig_height, dpi = 200, device = ragg::agg_png)
}

# ---- Console summary ----------------------------------------------------------------

print(index_table |> slice_head(n = 15))
print(index_table |> arrange(index_raw) |> slice_head(n = 15))
print(state_ranking, n = 30)
print(exclaves |> st_drop_geometry() |> select(state, district, area_km2, gap_m, edge_share))
cat("national average, clipped:", national_avg, " raw:", mean(index_table$index_raw), "\n")
