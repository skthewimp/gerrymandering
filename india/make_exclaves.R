# Constituencies with exclaves: pieces stranded inside other constituencies
#
# A Lok Sabha constituency in more than one piece is often innocent: islands
# (Andaman, Lakshadweep, Ramanathapuram), or a piece cut off by a state or
# national border (Puducherry, Cooch Behar). What is left once those are set
# aside is a piece entirely surrounded by other constituencies of the same
# state. Nothing geographic forces that, so these are arguably the worst cases
# of gerrymandering.
#
# Rule for a piece to count as an exclave:
#   1. it is not the constituency's largest piece
#   2. less than 5% of its outline lies on the state outline (coast, state or
#      national border) - so islands and cross-border pieces are excused
#   3. it is at least 1 sq km (drops digitisation crumbs)
#   4. it is at least 50 m from the main piece (drops pieces that only touch
#      the main body at a point)
#
# Boundaries: 2008 delimitation, except Assam (2023).

library(sf)
library(dplyr)
library(ggplot2)
library(patchwork)

# ---- Inputs and rule parameters --------------------------------------------

# Paths are relative to the repo root: run as  Rscript india/<script>.R
out_dir  <- "india"

pc_file         <- "data/india/india_pc_2019.shp"
assam_2023_file <- "data/india/assam_2023/S03_PC.shp"

max_edge_share  <- 0.05   # share of a piece's outline allowed on the state outline
min_piece_km2   <- 1      # smaller pieces are treated as digitisation noise
min_gap_m       <- 50     # pieces closer than this to the main body don't count
edge_tolerance  <- 300    # metres; how close to the state outline counts as "on" it
ring_below_km2  <- 20     # exclaves smaller than this get a ring so they can be found

india_crs <- 7755         # WGS 84 / India NSF LCC, metres

# ---- Look (same as the other figures) --------------------------------------

accent     <- "#C2452D"   # the exclave
main_body  <- "#8C8C8C"   # the rest of the constituency
context_lo <- "#EFEFEF"   # other constituencies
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

title_case <- function(x) {
  tools::toTitleCase(tolower(x)) |>
    sub(pattern = "\\((St|Sc)\\)", replacement = "(\\U\\1)", perl = TRUE)
}

# ---- Data: current boundaries ----------------------------------------------

pcs_2008 <- st_read(pc_file, quiet = TRUE) |>
  st_make_valid() |>
  transmute(state = title_case(ST_NAME), pc = title_case(PC_NAME))

assam_2023 <- st_read(assam_2023_file, quiet = TRUE) |>
  st_make_valid() |>
  transmute(state = "Assam", pc = PC_NAME)

pcs <- pcs_2008 |>
  filter(state != "Assam") |>
  bind_rows(assam_2023) |>
  st_transform(india_crs) |>
  st_make_valid() |>
  mutate(key = paste(state, pc, sep = " | "))   # pc names repeat across states (e.g. Hamirpur)

states <- pcs |>
  group_by(state) |>
  summarise() |>
  st_make_valid()

# Band around each state's outline (coast + borders, including any holes)
state_edges <- states |>
  st_boundary() |>
  st_buffer(edge_tolerance)

# ---- Split every constituency into its pieces ------------------------------

pieces <- pcs |>
  st_cast("MULTIPOLYGON", warn = FALSE) |>
  st_cast("POLYGON", warn = FALSE) |>
  mutate(area_km2 = as.numeric(st_area(geometry)) / 1e6) |>
  group_by(state, pc) |>
  mutate(is_main = area_km2 == max(area_km2)) |>
  ungroup()

main_pieces <- pieces |> filter(is_main)

candidates <- pieces |>
  filter(!is_main, area_km2 >= min_piece_km2)

# ---- Apply the rule ---------------------------------------------------------

# Share of each candidate's outline that runs along its state's outline
candidate_outlines <- st_boundary(st_geometry(candidates))
own_state_edge     <- st_geometry(state_edges)[match(candidates |> pull(state), states |> pull(state))]

edge_length <- mapply(
  function(outline, edge) sum(as.numeric(st_length(st_intersection(st_sfc(outline, crs = india_crs),
                                                                    st_sfc(edge, crs = india_crs))))),
  candidate_outlines, own_state_edge
)

# Distance from each candidate to the main piece of its own constituency
own_main <- st_geometry(main_pieces)[match(candidates |> pull(key), main_pieces |> pull(key))]

gap_m <- mapply(
  function(piece, main) as.numeric(st_distance(st_sfc(piece, crs = india_crs), st_sfc(main, crs = india_crs))),
  st_geometry(candidates), own_main
)

exclaves <- candidates |>
  mutate(
    edge_share = edge_length / as.numeric(st_length(candidate_outlines)),
    gap_m      = gap_m
  ) |>
  filter(edge_share < max_edge_share, gap_m >= min_gap_m) |>
  arrange(desc(area_km2))

# One row per constituency (key check before charting)
stopifnot(!anyDuplicated(exclaves |> pull(key)))

print(exclaves |> st_drop_geometry() |> select(state, pc, area_km2, gap_m, edge_share))

# ---- Figure: one panel per constituency, largest exclave first -------------

make_panel <- function(i) {
  this_exclave <- exclaves |> slice(i)
  this_pc      <- pcs |> filter(key == this_exclave |> pull(key))

  # Square frame around the whole constituency, a little padded
  box   <- st_bbox(this_pc)
  half  <- max(box["xmax"] - box["xmin"], box["ymax"] - box["ymin"]) * 0.6
  mid_x <- (box["xmin"] + box["xmax"]) / 2
  mid_y <- (box["ymin"] + box["ymax"]) / 2

  # Ring around small exclaves so even a 3 sq km speck is findable
  ring_at <- st_point_on_surface(st_geometry(this_exclave))
  ring_size <- if (this_exclave |> pull(area_km2) < ring_below_km2) 7 else NA

  ggplot() +
    geom_sf(data = pcs |> filter(state == this_exclave |> pull(state)),
            fill = context_lo, colour = "white", linewidth = 0.3) +
    geom_sf(data = this_pc, fill = main_body, colour = NA) +
    geom_sf(data = this_exclave, fill = accent, colour = NA) +
    geom_sf(data = ring_at, shape = 21, size = ring_size, stroke = 0.7,
            colour = accent, fill = NA) +
    coord_sf(crs = india_crs, datum = NA, expand = FALSE,
             xlim = c(mid_x - half, mid_x + half),
             ylim = c(mid_y - half, mid_y + half)) +
    labs(
      title    = this_exclave |> pull(pc),
      subtitle = sprintf("%s · %s sq km, %s km away",
                         this_exclave |> pull(state),
                         scales::comma(this_exclave |> pull(area_km2), accuracy = 1),
                         scales::number(this_exclave |> pull(gap_m) / 1000, accuracy = 0.1))
    ) +
    theme_map +
    theme(
      plot.title    = element_text(size = 11, face = "bold", colour = ink,
                                   margin = margin(b = 1)),
      plot.subtitle = element_text(size = 8.5, colour = ink_muted,
                                   margin = margin(b = 4)),
      plot.margin   = margin(8, 8, 8, 8)
    )
}

n_exclaves <- nrow(exclaves)

exclave_fig <- wrap_plots(lapply(seq_len(n_exclaves), make_panel), ncol = 4) +
  plot_annotation(
    title    = sprintf("%d Lok Sabha constituencies have a piece stranded inside other constituencies",
                       n_exclaves),
    subtitle = "Red: the exclave (ringed when small). Grey: the rest of the constituency. No coast, border or island explains the split",
    caption  = paste(
      "Source: Election Commission constituency shapes (2008 delimitation; Assam 2023).",
      "Excludes islands and pieces cut off by a state or national border, pieces under 1 sq km,",
      "\nand pieces touching the main body. Gaps under 1 km may be a river or a mapping artefact.",
      "Each map is on its own scale."
    ),
    theme = theme_map + theme(plot.margin = margin(14, 14, 10, 14))
  )

n_rows <- ceiling(n_exclaves / 4)

ggsave(file.path(out_dir, "6_constituencies_with_exclaves.pdf"), exclave_fig,
       width = 11, height = 2.7 * n_rows + 1.3, device = pdf)
ggsave(file.path(out_dir, "6_constituencies_with_exclaves.png"), exclave_fig,
       width = 11, height = 2.7 * n_rows + 1.3, dpi = 200, device = ragg::agg_png)
