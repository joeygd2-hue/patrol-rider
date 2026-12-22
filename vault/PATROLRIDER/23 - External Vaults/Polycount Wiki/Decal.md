---
source: https://wiki.polycount.com/wiki/Decal
revision: 6903
revision_date: 2015-10-02T00:22:19Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Decal?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Decal

A texture with [transparency](Opacity%20Map.md) on a floating polygon, so that it appears to be painted directly on the underlying mesh. Decals are commonly used for effects such as bullet marks, graffiti, broken edges, and tire tracks.

When placing decals, care must be taken to avoid [Z-Fighting](https://wiki.polycount.com/wiki/Z-Fighting). However if you use a shader with depth offset this completely avoids Z-fighting.

To only influence normals of the underlying surface, use deferred rendering and a shader with per-channel GBuffer mixing. See [Decal technique from Star Citizen](http://www.polycount.com/forum/showpost.php?p=2357033&postcount=38).

For hard-edged decals use "[alpha test](https://wiki.polycount.com/wiki/Transparency_map)" because this is usually cheaper to render. If the decals must be softer (tire tracks in a racing game) then use [alpha blend](https://wiki.polycount.com/wiki/Transparency_map) instead. See also [MultiTexture](https://wiki.polycount.com/wiki/MultiTexture).

Another common use is for blob shadows, which are soft dark circles under a model. Blob shadows are usually faster to render than using shadow-casting lights, and can replicate the look of soft shadowing.

[image: Blob shadow example. Image by [Eric Chadwick](https://wiki.polycount.com/wiki/File:http%3A//ericchadwick.com).](blob_shadows.jpg "Blob shadow example. Image by Eric Chadwick.")  

## Tutorials

![](images/Decals_crytek.png)  
[Using Decals for Destroyed Structures](http://freesdk.crydev.net/display/SDKDOC3/Using+Decals+for+Destroyed+Structures) - from the [CryENGINE Art Asset Creation Guide](http://freesdk.crydev.net/display/SDKDOC3/Home) - Using alpha blended decals for broken concrete edges.

![](images/Decals_nyhlen.png)  
[Broken concrete for CE3 (Tutorial)](http://www.polycount.com/forum/showthread.php?t=100867) - by [Valdemar 'sltrOlsson' Nyhlén](http://vnyhlen.se/) - Video tutorials using Zbrush and Maya to generate tiled maps for broken concrete edges.

![](images/Decals_schreibt.png)  
[Fallout 3 – Edges](http://simonschreibt.de/gat/fallout-3-edges/) from Simon Schreibt - Investigating decal usage in Fallout 3.

![](images/Door_decals_img.jpg)  
[Decal technique from Star Citizen](http://www.polycount.com/forum/showthread.php?t=155894) - By [Kristóf 'Obscura' Lovas](http://www.polycount.com/forum/member.php?u=40578) - Text based tutorial for creating decals in "Star Citizen style", and using them in Unreal Engine.

------------------------------------------------------------------------

[Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique)
