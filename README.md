# Gerrymandering charts: India and the US

Everything I've done on gerrymandering, in one place: a 2016 piece in Mint, a 2019 one in Forbes India, and a 2026 remake with a better index, a map of exclaves, and the same analysis for US congressional districts.

See `blog-post.md` for the story and `dev-log.md` for how it was built.

## The measure

A compact district fills most of the land inside its convex hull (the shape you get by stretching a rubber band around it). A gerrymandered one snakes about and leaves big gaps.

The 2019 version of this analysis (`archive/2019-forbes-article/code/gerrymandering graphs.R`) used

    index_2019 = district area / convex hull area

That penalises a district for land it could never have had: sea beyond a coast, or land across a state or national border. Chittoor (along the AP-Tamil Nadu border) and Hawaii's 2nd district (spread across islands) both looked badly gerrymandered under it.

So the hull is clipped to the state first:

    index_clipped = district area / area of (convex hull ∩ state)

The state is the union of its own districts, so it stops at the coast, at state borders and at national borders all at once. Whatever hull area is left is land the district could have taken but didn't. 1 = perfectly convex. Lower = more gerrymandered.

## Exclaves

A piece of a district counts as an exclave when all of these hold:

1. it is not the district's largest piece
2. less than 5% of its outline lies on the state outline (within 300 m), so islands and pieces cut off by a border are excused
3. it is at least 1 sq km (drops digitisation crumbs)
4. it is at least 50 m from the main piece (drops pieces that only touch it at a point)

These are arguably the worst gerrymanders, since nothing in geography forces them.

## Layout

```
india/     scripts, figures and the index CSV for Lok Sabha constituencies
us/        the same for US congressional districts
data/      every shapefile the scripts read (India and US)
archive/   the 2016 Mint and 2019 Forbes India versions: articles, charts, old code
```

### India (`india/`)

| File | What it does |
|---|---|
| `make_maps.R` | Figures 1-3: Padmanabhanagar, the four Bangalore Lok Sabha seats, Bangalore North with its hull |
| `gerrymander_index_clipped.R` | Both indices for every Lok Sabha seat, writes `gerrymander_index.csv` |
| `make_top12_and_states.R` | Figure 4 (12 most gerrymandered seats) and figure 5 (most and least gerrymandered states). Reads `gerrymander_index.csv` |
| `make_exclaves.R` | Figure 6: the 16 constituencies with exclaves |
| `check_exclaves.R` | Checks each exclave against an independent assembly-constituency layer |
| `gerrymandering_substack.html` | The article with links, ready to paste into Substack |

Run `gerrymander_index_clipped.R` before `make_top12_and_states.R`. The others stand alone. Everything is computed in EPSG:7755 (India NSF LCC, metres).

### US (`us/`)

| File | What it is |
|---|---|
| `gerrymander_us.R` | The whole US pipeline: index, exclaves and figures |
| `us_gerrymander_index.csv` | Both indices for all 429 ranked districts |
| `us_exclaves.csv` | Exclaves found (one: TN-02) |
| `us_1_most_gerrymandered_districts.png/.pdf` | The 12 most gerrymandered districts |
| `us_2_most_and_least_gerrymandered_states.png/.pdf` | States with 10+ districts, most and least gerrymandered |

Computed in EPSG:5070 (Conus Albers). Differences from the India method:

- Multi-piece districts are ranked. India dropped them, but in the US that would throw out most coastal districts because of islands, and the clip already handles islands.
- At-large states (district = whole state) and non-voting delegates are left out, since nobody drew those lines.
- The exclave figure is drawn only when there are at least two exclaves. There is one, so it isn't drawn.

### Data (`data/`)

| Path | What | Source |
|---|---|---|
| `data/india/india_pc_2019.*` | Lok Sabha constituencies, 2008 delimitation | 2019 working copy, original source not recorded (probably DataMeet) |
| `data/india/assam_2023/S03_PC.*` | Assam Lok Sabha constituencies, 2023 re-delimitation | [shijithpk/2024_maps_supplement](https://github.com/shijithpk/2024_maps_supplement), via [skthewimp/india-constituency-maps](https://github.com/skthewimp/india-constituency-maps) |
| `data/india/India_AC.*` | Assembly constituencies (used for Padmanabhanagar) | 2018 working copy, original source not recorded (probably DataMeet) |
| `data/india/india_assembly.*` | Assembly constituencies, post-2008 (used to check exclaves) | [skthewimp/india-constituency-maps](https://github.com/skthewimp/india-constituency-maps) |
| `data/india/bbmpwards/` | BBMP ward boundaries, 2012 (no CRS in the file; it is WGS 84) | BBMP |
| `data/us/cb_2025_us_cd119_500k/` | Congressional districts, 119th Congress, 1:500k | [US Census Bureau](https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_cd119_500k.zip) (public domain) |
| `data/us/cb_2025_us_state_500k/` | States, for names | [US Census Bureau](https://www2.census.gov/geo/tiger/GENZ2025/shp/cb_2025_us_state_500k.zip) (public domain) |

The MIT licence covers the code and charts. The shapefiles carry whatever terms their sources set.

### Archive (`archive/`)

| Folder | What |
|---|---|
| `2016-mint-article/` | The original Mint piece (Word, Pages, PDF) |
| `2016-original-code/` | The first version of the code, using `sp`/`rgeos` (copied from the `elections` repo) |
| `2019-forbes-article/` | The Forbes India version: article, spreadsheet, chart PDFs (`gerrymander.pdf` is the 2019 draft chart deck) |
| `2019-forbes-article/code/` | The 2019 `sf` code (`gerrymandering graphs.R`) and its raw output |

The archive code is left as it was, so its paths point at where the files used to live.

## Running

R with `sf`, `dplyr`, `ggplot2`, `patchwork`, `ragg` and `scales`. Paths are relative to the repo root, so run from there:

```
Rscript india/gerrymander_index_clipped.R
Rscript india/make_maps.R
Rscript india/make_top12_and_states.R
Rscript india/make_exclaves.R
Rscript us/gerrymander_us.R
```

## Results

### India (current boundaries)

- Average Lok Sabha seat fills 77% of its clipped hull.
- Most gerrymandered: Kaziranga (43%), Mavelikkara (48%), Bangalore North (51%).
- Clipping changes the ranking a lot. Nabarangpur goes from #6 to #384, Chittoor from #9 to #199, Gurgaon from #12 to #223.
- States (10+ seats): West Bengal (74%) and Punjab (75%) most gerrymandered, Madhya Pradesh (79%) and Haryana (82%) least.
- 16 constituencies have exclaves.

### US (119th Congress, elected 2024)

- Average district fills 76%, about the same as India.
- Most gerrymandered: IL-17 (38%), IL-13 (39%), TX-33 (39%). Five of the top 12 are in Illinois, four in Texas.
- States (10+ districts): Illinois (59%) by a distance, then New Jersey and Texas (68%). Least: Michigan (82%) and Florida (85%).
- One exclave, TN-02: 1.4 sq km, 0.6 km from the rest, on the McMinn-Monroe county line. No river there in OpenStreetMap, so it may be an artefact of census blocks.

## Caveats

- The US numbers are for the 2024 maps. Several states (Texas and California for sure) redrew for 2026; those lines aren't in the Census national files yet.
- Under Assam's 2023 lines, the old #1 seat Kaliabor is now Kaziranga.
- Piece counts don't always match. `india/make_top12_and_states.R` counts pieces on the raw shapefile, while `gerrymander_index.csv` counts them after reprojecting and `st_make_valid`. Dausa is one piece in the first and two in the second (it wraps around part of Bharatpur's exclave). That is why it's #9 in figure 4 even though the CSV marks it as multi-piece.
- Exclaves were checked against an assembly-constituency layer and against OpenStreetMap water, but that layer probably comes from the same source as the PC file. Gaps under 1 km (e.g. Bardhaman-Durgapur, 200 m) may be a river or a mapping artefact. Karimganj (2023 lines) and Ghazipur could not be checked.
- The article body in `india/gerrymandering_substack.html` still has the 2019 numbers (Kaliabor 39% at #1, Assam and West Bengal worst). Only the intro note has been updated.

## Licence

MIT. See `LICENSE`.
