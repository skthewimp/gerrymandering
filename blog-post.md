# Revisiting gerrymandering, seven years on

Sometime in 2016 I wrote a piece in Mint about India's most gerrymandered constituencies. In 2019, just before the Lok Sabha elections, I redid it for Forbes India, with a slightly better measure and some rather default-looking ggplot maps. And then I forgot about it, until I went looking for it on my computer recently and found bits of it scattered across several folders.

So this repo puts it all in one place, and also makes the analysis better.

The basic funda is simple. Take a constituency, stretch a rubber band around it (the convex hull), and see how much of the area inside the band the constituency actually fills. A nice compact blob fills nearly all of it. Something that snakes around picking up favourable neighbourhoods fills much less. Bangalore North fills only about half its hull, and that was where the original piece started.

The problem with that measure, which I'd sort of ignored in 2019, is that it punishes constituencies for things nobody chose. Chittoor runs along the Andhra-Tamil Nadu border, and its hull spills into Tamil Nadu - land it could never have had. Coastal seats get punished for the sea. So the new version clips the hull to the state before measuring. The "state" here is just the union of all its constituencies, which conveniently stops at the coast, at state borders and at the international border, all in one go.

That changes the rankings quite a bit. Nabarangpur goes from 6th most gerrymandered to 384th. Chittoor goes from 9th to 199th. But Kaziranga (what used to be Kaliabor, before Assam was re-delimited in 2023), Mavelikkara and Bangalore North stay right at the top. They are actually weird shapes, borders or no borders.

Then there are exclaves - bits of a constituency stranded inside other constituencies, with no island or border to explain them. These, in my view, are the worst at gerrymandering, since nothing in geography forces you to draw a line like that. India has 16 of them. A couple might be rivers or mapping artefacts, and I've tried to check each one.

And then since the code was all there, I ran it on US congressional districts. Interestingly, the average US district fills 76% of its clipped hull, almost exactly the same as India's 77%. Illinois is by far the most gerrymandered state (59%), and Florida and Michigan the least. The US has almost no exclaves though - one tiny 1.4 sq km piece in Tennessee, which is probably an artefact of how census blocks were assigned. Contiguity is a legal requirement there, so I suppose that's not surprising.

One caveat on the US numbers - these are the maps used in the 2024 elections. Several states (Texas and California, for sure) have redrawn for 2026, and those maps aren't in the Census files yet. Texas in particular will probably look rather different.

Everything is in R, using `sf`. The shapefiles are in the repo, so you can clone it and rerun everything. If you find a constituency that I've wrongly called an exclave, do let me know.
