# Check each exclave against (a) the independent assembly-constituency layer and
# (b) what sits in the gap between the exclave and its main body.
suppressMessages({library(sf); library(dplyr)})
# Run from the repo root: Rscript india/check_exclaves.R

# Re-run detection quietly, keep `exclaves`, `pcs`, `main_pieces`
invisible(capture.output(suppressWarnings(source("india/make_exclaves.R"))))
rm_files <- file.remove("Rplots.pdf")

acs <- st_read("data/india/india_assembly.shp", quiet = TRUE) |>
  st_make_valid() |> st_transform(india_crs) |> st_make_valid()

for (i in seq_len(nrow(exclaves))) {
  ex   <- exclaves |> slice(i)
  main <- main_pieces |> filter(key == ex |> pull(key))

  # (a) ACs covering the exclave, and which PC they belong to
  hit <- suppressWarnings(st_intersection(acs, st_geometry(ex))) |>
    mutate(share = as.numeric(st_area(geometry)) / (ex$area_km2 * 1e6)) |>
    filter(share > 0.05) |> st_drop_geometry() |>
    transmute(ac = AC_NAME, ac_pc = PC_NAME, share = round(share, 2))

  # (b) shortest line from exclave to main body, and what it crosses
  link <- st_nearest_points(st_geometry(ex), st_geometry(main))
  mid  <- st_line_sample(link, sample = 0.5) |> st_cast("POINT")
  crossed <- pcs[lengths(st_intersects(pcs, mid)) > 0, ] |> pull(pc)
  mid_ll <- st_coordinates(st_transform(mid, 4326))

  cat(sprintf("\n== %s (%s): %.1f km2, gap %.0f m, gap midpoint %.5f, %.5f, gap lies in PC: %s\n",
              ex$pc, ex$state, ex$area_km2, ex$gap_m, mid_ll[2], mid_ll[1],
              ifelse(length(crossed) == 0, "NONE", paste(crossed, collapse = ", "))))
  print(hit)
}

cat("\n\n#### Rebuild each PC from the AC layer and see if the exclave is detached there too\n")
for (i in seq_len(nrow(exclaves))) {
  ex <- exclaves |> slice(i)
  ac_hit <- suppressWarnings(st_intersection(acs, st_geometry(ex))) |>
    mutate(share = as.numeric(st_area(geometry)) / (ex$area_km2 * 1e6)) |>
    slice_max(share, n = 1)
  pc_name <- ac_hit$PC_NAME; st <- ac_hit$ST_NAME
  rebuilt <- acs |> filter(PC_NAME == pc_name, ST_NAME == st) |> st_union() |>
    st_cast("POLYGON") |> st_sf(geometry = _) |> mutate(a = as.numeric(st_area(geometry)) / 1e6)
  main_r <- rebuilt |> slice_max(a, n = 1)
  piece_r <- rebuilt[lengths(st_intersects(rebuilt, st_point_on_surface(st_geometry(ex)))) > 0, ]
  if (nrow(piece_r) == 0) { cat(sprintf("%-20s AC layer: exclave spot not in rebuilt PC\n", ex$pc)); next }
  same_as_main <- isTRUE(all.equal(piece_r$a[1], main_r$a))
  gap <- if (same_as_main) 0 else as.numeric(st_distance(piece_r, main_r))
  cat(sprintf("%-20s AC layer: rebuilt PC has %d pieces; exclave spot is %s (piece %.1f km2, gap %.0f m)\n",
              ex$pc, nrow(rebuilt), ifelse(same_as_main, "JOINED to main body", "DETACHED"),
              piece_r$a[1], gap))
}
