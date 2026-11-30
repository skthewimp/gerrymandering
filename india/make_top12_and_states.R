# Remake the two PDFs attached to gerrymandering_forbes.docx
#
# 1. The 12 most gerrymandered Lok Sabha constituencies
#    (original: "most gerrymandered.pdf", one state map per page)
# 2. The two most and two least gerrymandered states
#    (original: "most gerrymandered states.pdf")
#
# Gerrymander index = constituency area / area of its convex hull, with the
# hull first clipped to the state (so sea, other states and other countries
# don't count against a constituency). Index values come from
# gerrymander_index.csv, built by gerrymander_index_clipped.R - run that first.
# As in the article, constituencies in more than one piece are left out of
# the ranking, and state rankings only cover states with 10+ constituencies.

library(sf)
library(dplyr)
library(ggplot2)
library(patchwork)

# ---- Inputs ----------------------------------------------------------------

# Paths are relative to the repo root: run as  Rscript india/<script>.R
out_dir  <- "india"
pc_file  <- "data/india/india_pc_2019.shp"

# Assam was re-delimited in 2023 (in force from the 2024 Lok Sabha election).
# Both figures use these lines for Assam; every other state is unchanged.
assam_2023_file <- "data/india/assam_2023/S03_PC.shp"

index_file <- file.path(out_dir, "gerrymander_index.csv")

n_constituencies   <- 12   # how many of the most gerrymandered to show
min_state_seats    <- 10   # states smaller than this are not ranked

# ---- Look (same as make_maps.R) ---------------------------------------------

accent     <- "#C2452D"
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

source_note <- "Source: Election Commission constituency shapes (2008 delimitation)."

title_case <- function(x) {
  tools::toTitleCase(tolower(x)) |>
    sub(pattern = "\\((St|Sc)\\)", replacement = "(\\U\\1)", perl = TRUE)   # keep (ST) / (SC) reservation tags upper case
}

# Every panel gets a square frame around its shape, in a metric projection,
# so panels come out the same size however long or squat the shape is.
india_crs <- 7755   # WGS 84 / India NSF LCC

square_frame <- function(shape, pad = 0.04) {
  box  <- st_bbox(st_transform(shape, india_crs))
  half <- max(box["xmax"] - box["xmin"], box["ymax"] - box["ymin"]) * (0.5 + pad)
  mid_x <- (box["xmin"] + box["xmax"]) / 2
  mid_y <- (box["ymin"] + box["ymax"]) / 2
  coord_sf(crs = india_crs, datum = NA, expand = FALSE,
           xlim = c(mid_x - half, mid_x + half),
           ylim = c(mid_y - half, mid_y + half))
}

# ---- Data: gerrymander index for every constituency ------------------------

pcs <- st_read(pc_file, quiet = TRUE) |>
  st_make_valid() |>
  mutate(
    n_parts = lengths(geometry),                # parts of the multipolygon
    index   = as.numeric(st_area(geometry)) /
              as.numeric(st_area(st_convex_hull(geometry))),
    pc      = title_case(PC_NAME),
    state   = title_case(ST_NAME)
  )

assam_2023 <- st_read(assam_2023_file, quiet = TRUE) |>
  st_make_valid() |>
  mutate(
    n_parts = lengths(geometry),
    index   = as.numeric(st_area(geometry)) /
              as.numeric(st_area(st_convex_hull(geometry))),
    pc      = PC_NAME,
    state   = "Assam"
  )

# Current boundaries: 2008 delimitation everywhere except Assam (2023)
pcs_current <- pcs |>
  filter(state != "Assam") |>
  select(state, pc, n_parts) |>
  bind_rows(assam_2023 |> select(state, pc, n_parts))

# Swap in the clipped index (hull cut to the state) from gerrymander_index.csv
clipped_index <- read.csv(index_file) |>
  select(state, pc, index = index_clipped)

pcs_current <- pcs_current |>
  left_join(clipped_index, by = c("state", "pc"))

stopifnot(!anyNA(pcs_current |> pull(index)))

# National average, single-piece constituencies only (as in the article)
national_avg <- pcs_current |>
  filter(n_parts == 1) |>
  summarise(avg = mean(index)) |>
  pull(avg)

# ---- Figure 1: the 12 most gerrymandered constituencies ---------------------

most_gerrymandered <- pcs_current |>
  filter(n_parts == 1) |>
  arrange(index) |>
  slice_head(n = n_constituencies)

# One panel per constituency, each on its own scale: the shape is the message.
# Dashed outline = convex hull cut to the state; the grey gap is land the
# constituency could have taken but doesn't. Thin solid line = state outline.
make_panel <- function(rank) {
  this_pc      <- most_gerrymandered |> slice(rank)
  this_state   <- pcs_current |> filter(state == this_pc |> pull(state)) |> st_union()
  this_hull    <- st_convex_hull(this_pc)
  clipped_hull <- st_intersection(st_geometry(this_hull), this_state)

  ggplot() +
    geom_sf(data = clipped_hull, fill = context_lo, colour = ink,
            linewidth = 0.3, linetype = "22") +
    geom_sf(data = this_pc, fill = accent, colour = NA) +
    # State outline only where it cuts this hull, so stray borders don't clutter
    geom_sf(data = st_intersection(st_boundary(this_state), st_geometry(this_hull)),
            colour = ink_muted, linewidth = 0.4) +
    square_frame(this_hull) +
    labs(
      title    = sprintf("%d. %s", rank, this_pc |> pull(pc)),
      subtitle = sprintf("%s, fills %s",
                         this_pc |> pull(state),
                         scales::percent(this_pc |> pull(index), accuracy = 1))
    ) +
    theme_map +
    theme(
      plot.title    = element_text(size = 11, face = "bold", colour = ink,
                                   margin = margin(b = 1)),
      plot.subtitle = element_text(size = 9, colour = ink_muted,
                                   margin = margin(b = 4)),
      plot.margin   = margin(8, 8, 8, 8)
    )
}

top12 <- wrap_plots(lapply(seq_len(n_constituencies), make_panel), ncol = 4) +
  plot_annotation(
    title    = "India's most gerrymandered constituencies fill barely half the land around them",
    subtitle = sprintf("Red: the constituency. Dashed: the tightest convex shape around it, cut at the state border or coast (solid line).\nThe average constituency fills %s",
                       scales::percent(national_avg, accuracy = 1)),
    caption  = paste(source_note,
                     "Assam uses its 2023 boundaries.",
                     "Each map is on its own scale. Constituencies in more than one piece are not ranked."),
    theme    = theme_map + theme(plot.margin = margin(14, 14, 10, 14))
  )

ggsave(file.path(out_dir, "4_most_gerrymandered_constituencies.pdf"), top12,
       width = 11, height = 10.5, device = pdf)
ggsave(file.path(out_dir, "4_most_gerrymandered_constituencies.png"), top12,
       width = 11, height = 10.5, dpi = 200, device = ragg::agg_png)

# ---- Figure 2: two most and two least gerrymandered states ------------------

state_ranking <- pcs_current |>
  st_drop_geometry() |>
  group_by(state) |>
  summarise(avg_index = mean(index), seats = n()) |>
  filter(seats >= min_state_seats) |>
  arrange(avg_index)

states_to_show <- bind_rows(
  state_ranking |> slice_head(n = 2) |> mutate(group = "Most gerrymandered"),
  state_ranking |> slice_tail(n = 2) |> mutate(group = "Least gerrymandered")
)

# Shared colour scale across all four maps so shades compare between states
index_limits <- pcs_current |>
  filter(state %in% (states_to_show |> pull(state))) |>
  pull(index) |>
  range()

make_state_panel <- function(state_name) {
  this_state <- pcs_current |> filter(state == state_name)
  this_avg   <- states_to_show |> filter(state == state_name) |> pull(avg_index)
  this_group <- states_to_show |> filter(state == state_name) |> pull(group)

  ggplot(this_state) +
    geom_sf(aes(fill = index), colour = "white", linewidth = 0.25) +
    scale_fill_gradient(
      low = accent, high = "#F3E3DF",          # darker = fills less of its hull
      limits = index_limits,
      labels = scales::label_percent(accuracy = 1),
      breaks = c(0.5, 0.6, 0.7, 0.8),
      name   = "Share of convex hull filled"
    ) +
    square_frame(this_state, pad = 0.01) +
    labs(
      title    = if_else(state_name == "Assam", "Assam (2023 boundaries)", state_name),
      subtitle = sprintf("%s: average constituency fills %s",
                         this_group, scales::percent(this_avg, accuracy = 1))
    ) +
    theme_map +
    theme(
      plot.title    = element_text(size = 12, face = "bold", colour = ink,
                                   margin = margin(b = 1)),
      plot.subtitle = element_text(size = 9, colour = ink_muted,
                                   margin = margin(b = 4)),
      plot.margin   = margin(8, 8, 8, 8)
    )
}

states_fig <- wrap_plots(lapply(states_to_show |> pull(state), make_state_panel),
                         ncol = 2, guides = "collect") +
  plot_annotation(
    title    = sprintf("%s and %s have the most oddly shaped constituencies,\n%s and %s the least",
                       states_to_show$state[1], states_to_show$state[2],
                       states_to_show$state[4], states_to_show$state[3]),
    subtitle = "Each constituency shaded by how much of its convex hull (cut at the state border or coast) it fills. Darker = odder",
    caption  = paste(source_note,
                     "Assam uses its 2023 boundaries.",
                     sprintf("States with fewer than %d constituencies are not ranked.", min_state_seats)),
    theme    = theme_map + theme(plot.margin = margin(14, 14, 10, 14))
  ) &
  theme(
    legend.position  = "bottom",
    legend.title     = element_text(size = 9, colour = ink_muted, family = font),
    legend.text      = element_text(size = 8, colour = ink_muted, family = font),
    legend.title.position = "top",
    legend.key.width = unit(1.6, "cm"),
    legend.key.height = unit(0.25, "cm")
  )

ggsave(file.path(out_dir, "5_most_and_least_gerrymandered_states.pdf"), states_fig,
       width = 9, height = 10, device = pdf)
ggsave(file.path(out_dir, "5_most_and_least_gerrymandered_states.png"), states_fig,
       width = 9, height = 10, dpi = 200, device = ragg::agg_png)

print(most_gerrymandered |> st_drop_geometry() |> select(pc, state, index))
print(states_to_show)
