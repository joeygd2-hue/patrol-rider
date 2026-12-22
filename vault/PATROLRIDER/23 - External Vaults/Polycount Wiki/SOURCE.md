---
tags: [external-vault, source]
retrieved: 2026-12-22
---
# Source: Polycount Wiki

| | |
|---|---|
| URL | https://wiki.polycount.com/wiki/Polycount |
| Author | Polycount wiki contributors (game-art professionals; many pages by Eric Chadwick and Joe 'EarthQuake' Wilson) |
| Licence | CC BY-SA 3.0 (footer: 'Content is available under Creative Commons Attribution Share Alike unless otherwise noted'). Legal code: `LICENSE.txt`. Each page lists its revision id. |
| Version | 73 pages fetched through the public MediaWiki API on 2026-12-22 (revision id and date in each page's header), retrieved 2026-12-22 |

**What it is.** The game-art community's reference wiki: normal maps, baking, smoothing groups, topology, modular environments, texturing, PBR maps, LOD, polycount, lighting, UI, with diagrams and example images from working artists.

**What was copied.** 73 pages converted from MediaWiki markup to Markdown with pandoc (templates dropped), 235 images (downscaled, animated GIFs reduced to their first frame).

**What was left out.** The other ~335 wiki pages (character art, animation, tool pages, old tutorials), PDF and ZIP attachments (their own licences are not stated; linked online), 7 images that failed or were over 1.5 MB.

**Good for (PATROLRIDER).** Normal maps and baking done right (hard edges = UV splits, cages, padding), modular environment kits and trim sheets, why vertex count beats triangle count, LOD, edge padding numbers, value correction for tiling textures.

**Quality caveat.** Some pages are mainly link hubs to external tutorials; the long pages (Normal map, Texture Baking) are the gold.

**Changes made by PATROLRIDER.** Copied Markdown and images only; no scripts, plugins or agent-instruction files (`CLAUDE.md`, `AGENTS.md`); images downscaled/recompressed to keep the repository small. Text otherwise unchanged unless stated above. Index and digests: [[00 Index]].

**Link fixes.** Links to PDF attachments point to their file pages on wiki.polycount.com; links to pages we did not copy point to the online wiki.

**Image rights note.** The 235 images are **not committed** (`images/` is git-ignored): the wiki has a site-wide CC BY-SA notice, but many images are credited to individual artists and their own terms are not stated. Without the folder, image links in these pages are empty; open the page online (URL in its header) to see them. In local copies, many captions credit the original artist or company (for example "Image by Unity"), keep those credits. One image whose embedded metadata said "All rights reserved" (`Gamma-color-blending.jpg`) was removed and linked online instead. If a credited owner objects, remove the image and link to the wiki page.
