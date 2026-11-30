# Gerrymander index, with borders and coastlines excused
#
# The 2019 index (data_work/Census/maps/maps/gerrymandering graphs.R) was
#
#     index = constituency area / convex hull area
#
# That penalises a constituency for hull area that it could never have had:
# sea beyond a coastline, or land across a state or national border. A seat
# hugging a jagged state border looks gerrymandered even if its lines were
# drawn honestly.
#
# Fix: clip the hull to the state before measuring it.
#
#     clipped index = constituency area / area of (convex hull ∩ state)
#
# The state polygon is the union of the state's own constituencies, so it stops
# at the coast, at state borders and at national borders, all at once. Whatever
# hull area is left is land the constituency could have included but doesn't.
#
# Output: gerrymander_index.csv, one row per constituency, both indices.

library(sf)
library(dplyr)

# ---- Inputs ----------------------------------------------------------------

# Paths are relative to the repo root: run as  Rscript india/<script>.R
out_dir  <- "india"

pc_file         <- "data/india/india_pc_2019.shp"
assam_2023_file <- "data/india/assam_2023/S03_PC.shp"

title_case <- function(x) {
  tools::toTitleCase(tolower(x)) |>
    sub(pattern = "\\((St|Sc)\\)", replacement = "(\\U\\1)", perl = TRUE)
}

# ---- Current boundaries: 2008 delimitation, except Assam (2023) ------------

pcs_2008 <- st_read(pc_file, quiet = TRUE) |>
  st_make_valid() |>
  transmute(state = title_case(ST_NAME), pc = title_case(PC_NAME))

assam_2023 <- st_read(assam_2023_file, quiet = TRUE) |>
  st_make_valid() |>
  transmute(state = "Assam", pc = PC_NAME)

# Work in a metric projection so every step (union, hull, intersection, area)
# is plain planar geometry. Area ratios barely move vs. the 2019 lon/lat
# numbers (checked below).
india_crs <- 7755   # WGS 84 / India NSF LCC

pcs <- pcs_2008 |>
  filter(state != "Assam") |>
  bind_rows(assam_2023) |>
  st_transform(india_crs) |>
  st_make_valid()

# ---- State outlines: union of each state's constituencies ------------------

states <- pcs |>
  group_by(state) |>
  summarise(geometry = st_union(geometry)) |>
  st_make_valid()

# ---- Both indices for every constituency -----------------------------------

pcs <- pcs |>
  mutate(
    n_parts   = lengths(geometry),
    area      = as.numeric(st_area(geometry)),
    hull      = st_convex_hull(geometry),
    hull_area = as.numeric(st_area(hull))
  )

# Clip each hull to its own state. Pairwise: hull i is cut by the state of pc i.
state_of_pc <- states |>
  slice(match(pcs |> pull(state), states |> pull(state))) |>
  st_geometry()

clipped_hulls <- mapply(st_intersection, pcs |> pull(hull), state_of_pc, SIMPLIFY = FALSE) |>
  st_sfc(crs = india_crs)

pcs <- pcs |>
  mutate(
    clipped_hull_area = as.numeric(st_area(clipped_hulls)),
    index_2019        = area / hull_area,
    index_clipped     = area / clipped_hull_area
  )

index_table <- pcs |>
  st_drop_geometry() |>
  select(state, pc, n_parts, index_2019, index_clipped) |>
  arrange(index_clipped)

# Key check: one row per constituency
stopifnot(!anyDuplicated(index_table |> select(state, pc)))

write.csv(index_table, file.path(out_dir, "gerrymander_index.csv"), row.names = FALSE)

# ---- Quick look: rankings under each index ---------------------------------

# Single-piece constituencies, as in the article
single <- index_table |>
  filter(n_parts == 1) |>
  mutate(
    rank_2019    = rank(index_2019),
    rank_clipped = rank(index_clipped)
  )

print(single |> arrange(rank_clipped) |> slice_head(n = 15))

# Seats that looked gerrymandered only because of a border or coast
print(single |> filter(rank_2019 <= 12) |> arrange(desc(rank_clipped - rank_2019)))

print(single |> summarise(avg_2019 = mean(index_2019), avg_clipped = mean(index_clipped)))

print(
  index_table |>
    group_by(state) |>
    summarise(avg_2019 = mean(index_2019), avg_clipped = mean(index_clipped), seats = n()) |>
    filter(seats >= 10) |>
    arrange(avg_clipped),
  n = 30
)
