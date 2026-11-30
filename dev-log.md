# Dev log

Built with Claude Code, November 2026.

## Prompts, in order

1. "i might hae wrtiten an articlesometeims on gerrymandering. see if you can find it here on my computer"
2. "open the forbes doc in word."
3. "take the images in that doc and make them better, using my current data visualisation skills"
4. "also orthe PDF -remake"
5. "ok good. now take the docx and enrich it wiht links. and give it here in a waythat I candireclty copy and paste it into my substack editor so all the links and highlights get retained."
6. "actually assam has had its lines redrawn before 2024 elections, so can you redo the states png based onthat? the shapefile should be here on this computer"
7. "now can you redo figure 4? on top 12 gerrymandered."
8. "look at the code for gerrymandering level. can we improve it so taht coastlines and national or state borders can be excluded? the R code can be found onthiscomputer. i wrote it in 2019."
9. "ok one more - some constituencies have "exclaves". not explained by national orstate borders or actual islands. those are IMHO "worst at gerrymandering". make a map of all of those."
10. "yes checkallthese doubtfulcases. and then back to the state borders-you seem to have missedout some. like chittoor you show as gerrymandered but one side follows AP-TN border"
11. "repeat this gerrymandering analysis for US congressional districts. you'll need toget the data first"
12. "ok document this."
13. "let's consolidate all the gerrymandering stuff on this computer into one folder and make it a (public, MIT licensed) git repo"
14. "copy all the shapefile data from here also into this repo"
15. "what keynote deck is this?" / "remove it."

## Decisions

### Charts

- All maps use the same look: white background, Helvetica, one accent (`#C2452D`) for the district in question, mid grey for the rest of it, very light grey for neighbours. Titles state the finding.
- Small multiples get square frames, each on its own scale, because the shape is the message and the districts vary hugely in size.
- In figure 4, the dashed outline is the clipped hull, and the state border is drawn only where it cuts the hull. Drawing the whole state outline left stray fragments in each panel.
- The Bangalore seat labels in figure 2 are placed by hand. Automatic centroids landed on the wrong pieces after `st_cast` on mixed geometry types.

### Index

- The 2019 code computed area / hull area for single-piece seats only. The fix clips the hull to the state, where the state is the union of its own constituencies. That one step excuses coasts, state borders and national borders together, so no separate coastline layer is needed.
- Everything is projected (7755 for India, 5070 for the US) before the hull and intersection. Pairwise intersections in lon/lat via s2 failed with "degenerate edge" errors.
- Clipping moves a lot of seats. Nabarangpur goes from #6 to #384 and Chittoor from #9 to #199. Kaziranga, Mavelikkara and Bangalore North stay at the top.

### Assam

- Assam uses the 2023 re-delimitation, everything else the 2008 one. The source is shijithpk/2024_maps_supplement, found locally in `india-constituency-maps/redelimited/`.

### Exclaves

- Pieces are keyed on state | pc, because constituency names repeat across states (Hamirpur is in both Himachal and UP).
- The "on the state outline" test uses a 300 m buffer around the state boundary. A piece with less than 5% of its outline in that band is not explained by coast or border.
- To check the doubtful ones, each was compared against the assembly-constituency layer. Every non-Assam exclave is also detached when the PC is rebuilt from its ACs, and each piece belongs to an AC of the right PC. OpenStreetMap was queried for water within 400 m of each gap, with sleeps between queries to stay under Overpass rate limits. Ghazipur and Karimganj stayed unchecked.

### US

- Data: Census cartographic boundary files (1:500k, 2025 vintage), which are already clipped to the shoreline. The states are rebuilt from the union of districts, same as India.
- At-large states (`CD119FP` "00") and delegates ("98") are dropped. Districts are named like TX-35.
- Multi-piece districts are ranked, unlike India. Excluding them would drop much of the coast. The raw index had wrongly flagged HI-02, CA-42, CA-11 and FL-28 because of islands; the clipped index fixes that.
- Only one exclave (TN-02, 1.4 sq km). One speck doesn't make a chart, so the exclave figure is drawn only when there are at least two.

### Consolidation

- Searched the whole disk (Spotlight plus `find`) for gerrymandering files. Moved the ones that only belonged to this project: the 2026 charts folder, the 2016 Mint and 2019 Forbes files in `Mint/`, and the 2019 code, PDFs and Keynote deck in `data_work/`.
- Copied, rather than moved, anything that other work also uses: all shapefiles, and the 2016 `gerrymander.R` from the `elections` git repo.
- Skipped files that only mention gerrymandering in passing (lecture decks, blog exports, the Takshashila election course).
- Scripts now use paths relative to the repo root. After the move, every script was rerun from the root: the CSVs and PNGs came out byte-identical, and only the PDF timestamps changed.
- `Archive.zip` holds the same 2019 files that sit loose beside it, so it is kept in the folder but git-ignored.
- The archive code is left untouched, with its old paths.
- The 2019 Keynote deck (79 MB, mostly pasted TIFF screenshots) was dropped from the repo after the first push, and history rewritten. Its 7 slides are in `gerrymander.pdf`.

## Problems hit

- `lwgeom` wasn't installed. Areas use s2 instead, and `sf_use_s2(FALSE)` was dropped.
- The first Padmanabhanagar shape came from a stylised assembly map. Switched to `India_AC.shp`.
- The Cairo PDF device failed, so the scripts use `device = pdf` for PDFs and `ragg::agg_png` for PNGs.
- `pick(everything())` doesn't work inside `st_geometry`. Use `lengths(geometry)` to count parts.
- macOS bash 3.2 choked on array loops for downloads. Used a file of URLs with `while read`.

## Open items

- The Substack article body still has the 2019 numbers and doesn't mention the clipped index or exclaves.
- The figure footnotes don't yet credit shijithpk/2024_maps_supplement for the Assam 2023 shapes.
- The US analysis is for 2024 lines. Redo with 2026 maps once they're published.

<!-- codex-session:01a22aea-edb8-75b2-83d0-60c844621db1:start -->
## 2026-11-30 10:56 IST | Codex session `01a22aea-edb`

### User prompts
> produce an additional script here that can ingest a map of constituencies and determine some sort of extent of gerrymandering, based on our existing convex hull algo. maybe i'll want ot host this on my server sometime.
> Redo it to take a actual image and not a geojson so it is more widely usable. and output can actually mark out highly gerrymandered regions etc.
> Okay, so what do you call the server? Maybe I will create a subdomain on what you do. What do you want

### Work done
- Find local map images and check which ones score on the live site.
- Upload any of these local files to the [Constituency Shape Checker](https://gerrymander.karthiks.co/). All three scored on the live site. - [Bangalore constituencies — PNG](/Users/Karthik/Documents/work/gerrymandering...
- Touched files: `score_constituency_map.py`, `web/`

<!-- codex-session:01a22aea-edb8-75b2-83d0-60c844621db1:end -->

<!-- codex-session:01a22bdf-ab8e-7e81-999a-f5e55d5901e2:start -->
## 2026-11-30 15:23 IST | Codex session `01a22bdf-ab8`

### User prompts
> i need to update pi but having issuse: Pi Installer There are many agent harnesses but this one is yours Another pi command is on PATH, and this installer did not install it: /Users/Karthik/.cmuxterm/cmux-cli-shims/91...

### Work done
- Check which `pi` your shell runs. I’m using the caveman skill and will inspect the shim and install path.
- `pi --version` reports **1.7.0** through cmux. I checked npm and **1.7.0 is the latest release**. You’re already up to date. The installer saw the cmux shim first on `PATH`. That shim launches your existing npm instal...
- Touched files: `score_constituency_map.py`, `web/`

<!-- codex-session:01a22bdf-ab8e-7e81-999a-f5e55d5901e2:end -->
