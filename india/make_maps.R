# Redraw the three maps in gerrymandering_forbes.docx (Forbes, April 2019)
#
# 1. Padmanabhanagar assembly constituency ("hen doing ballet")
# 2. The four Lok Sabha constituencies within BBMP (city) limits
# 3. Bangalore North and its convex hull
#
# Gerrymander index = constituency area / area of its convex hull.
# Recomputed here from the same 2019 PC shapefile; it matches the article
# (Bangalore North 51%, Kaliabor 39%).

library(sf)
library(dplyr)
library(ggplot2)

# ---- Inputs ----------------------------------------------------------------

# Paths are relative to the repo root: run as  Rscript india/<script>.R
out_dir  <- "india"

pc_file    <- "data/india/india_pc_2019.shp"
ac_file    <- "data/india/India_AC.shp"
wards_file <- "data/india/bbmpwards/bbmpwards.shp"

# ---- Look ------------------------------------------------------------------

accent     <- "#C2452D"   # the focal constituency in every map
context    <- "#D9D9D9"   # other constituencies
context_lo <- "#EFEFEF"   # far context (bits of other PCs, hull gap)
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
    plot.caption.position = "plot",
    plot.margin = margin(14, 14, 10, 14)
  )

source_note <- "Source: Election Commission constituency shapes (2008 delimitation)."

# ---- Data ------------------------------------------------------------------

pcs <- st_read(pc_file, quiet = TRUE) |>
  st_make_valid()

acs <- st_read(ac_file, quiet = TRUE) |>
  st_make_valid()

# Ward shapefile has no CRS; its coordinates are plain lon/lat
wards <- st_read(wards_file, quiet = TRUE)
st_crs(wards) <- 4326
city_limits <- wards |>
  st_make_valid() |>
  st_union()

# ---- Map 1: Padmanabhanagar among Bangalore's assembly constituencies ------

bangalore_acs <- acs |>
  filter(PC_NAME %in% c("BANGALORE NORTH", "BANGALORE CENTRAL", "BANGALORE SOUTH")) |>
  mutate(is_focal = AC_NAME == "Padmanaba Nagar")

padmanabhanagar <- bangalore_acs |>
  filter(is_focal)

map1 <- ggplot() +
  geom_sf(data = bangalore_acs, fill = context, colour = "white", linewidth = 0.4) +
  geom_sf(data = padmanabhanagar, fill = accent, colour = "white", linewidth = 0.4) +
  # Label sits in the white space south of the city, tied by a short leader
  annotate("segment", x = 77.565, xend = 77.565, y = 12.897, yend = 12.875,
           colour = accent, linewidth = 0.4) +
  annotate("text", x = 77.565, y = 12.870, vjust = 1, label = "Padmanabhanagar",
           family = font, size = 4, colour = accent, fontface = "bold") +
  coord_sf(datum = NA, clip = "off") +
  labs(
    title    = "My assembly constituency, Padmanabhanagar,\nlooks like a hen doing ballet",
    subtitle = "Assembly constituencies of Bangalore North, Central and South",
    caption  = source_note
  ) +
  theme_map

ggsave(file.path(out_dir, "1_padmanabhanagar.png"), map1,
       width = 8, height = 8, dpi = 200, device = ragg::agg_png)

# ---- Map 2: the four Lok Sabha constituencies within city limits -----------

city_pcs <- pcs |>
  st_intersection(city_limits) |>
  mutate(area_m2 = as.numeric(st_area(geometry))) |>
  filter(area_m2 > 1e6) |>                     # drop boundary slivers between datasets
  mutate(
    name     = tools::toTitleCase(tolower(PC_NAME)),
    is_focal = PC_NAME == "BANGALORE NORTH",
    is_main  = grepl("BANGALORE", PC_NAME),
    fill     = case_when(is_focal ~ accent, is_main ~ context, TRUE ~ context_lo)
  )

# Hand-placed label points (lon, lat), checked against the render.
# Bangalore Rural's city part is a thin strip, so its label runs along it.
pc_labels <- tibble::tribble(
  ~name,               ~lon,    ~lat,   ~angle, ~colour,
  "Bangalore North",   77.582,  13.055,  0,     "white",
  "Bangalore Central", 77.670,  12.975,  0,     ink,
  "Bangalore South",   77.588,  12.920,  0,     ink,
  "Bangalore Rural",   77.510,  12.975, 70,     ink,
  "Chikkballapur",     77.576,  13.112,  0,     ink_muted
)

map2 <- ggplot(city_pcs) +
  geom_sf(aes(fill = fill), colour = "white", linewidth = 0.6) +
  geom_text(data = pc_labels, aes(lon, lat, label = name, colour = colour, angle = angle),
            family = font, size = 3.6, fontface = "bold") +
  scale_fill_identity() +
  scale_colour_identity() +
  coord_sf(datum = NA, clip = "off") +
  labs(
    title    = "Bangalore North wraps around the rest of the city",
    subtitle = "Lok Sabha constituencies within BBMP limits",
    caption  = source_note
  ) +
  theme_map

ggsave(file.path(out_dir, "2_bangalore_constituencies.png"), map2,
       width = 8, height = 8, dpi = 200, device = ragg::agg_png)

# ---- Map 3: Bangalore North and its convex hull ----------------------------

bangalore_north <- pcs |>
  filter(PC_NAME == "BANGALORE NORTH")

north_hull <- st_convex_hull(bangalore_north)

share_of_hull <- as.numeric(st_area(bangalore_north)) / as.numeric(st_area(north_hull))

all_index <- pcs |>
  mutate(
    n_parts = lengths(st_geometry(pcs)),      # parts of the multipolygon
    index   = as.numeric(st_area(geometry)) / as.numeric(st_area(st_convex_hull(geometry)))
  ) |>
  st_drop_geometry()

# National average excludes multi-part constituencies, as in the article
national_avg <- all_index |>
  filter(n_parts == 1) |>
  summarise(avg = mean(index)) |>
  pull(avg)

map3 <- ggplot() +
  geom_sf(data = north_hull, fill = context_lo, colour = ink, linewidth = 0.5,
          linetype = "22") +
  geom_sf(data = bangalore_north, fill = accent, colour = NA) +
  annotate("text", x = 77.40, y = 13.12, hjust = 0.5,
           label = "Convex hull: the tightest\nconvex shape around it",
           family = font, size = 3.6, colour = ink_muted, lineheight = 0.95) +
  annotate("text", x = 77.66, y = 12.96, hjust = 0.5,
           label = "Inside the hull,\noutside the constituency",
           family = font, size = 3.6, colour = ink_muted, lineheight = 0.95) +
  coord_sf(datum = NA, clip = "off") +
  labs(
    title    = sprintf("Bangalore North fills only %s of its convex hull",
                       scales::percent(share_of_hull, accuracy = 1)),
    subtitle = sprintf("The average Lok Sabha constituency fills %s",
                       scales::percent(national_avg, accuracy = 1)),
    caption  = paste(source_note,
                     "National average excludes constituencies in more than one piece.")
  ) +
  theme_map

ggsave(file.path(out_dir, "3_bangalore_north_hull.png"), map3,
       width = 8, height = 8.5, dpi = 200, device = ragg::agg_png)
