---
source: https://wiki.polycount.com/wiki/Smoothing_Groups
revision: 6422
revision_date: 2015-06-01T20:20:45Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Smoothing_Groups?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Smoothing Groups

# Smoothing Groups

3ds Max uses *Smoothing Groups* to create hard/soft edges between polygons, by splitting/combining [vertex normals](VertexNormal.md). When neighboring polygons do not share the same Smoothing Group, this creates a hard edge between them.

Maya uses *Harden Edge* and *Soften Edge* to do the same thing.

## UV Shells

To reduce shading errors with tangent-space [normal maps](https://wiki.polycount.com/wiki/NormalMap), it is best to split the UVs everywhere there are hard edges on the model.

However, hard edges are not needed for every UV edge. There can be more UV edges than there are hard edges, in fact more UV seams are often necessary to reduce texture warping.

Hard edges need to be separated in UV space, to allow the [tangent basis](Normal%20Map%20Technical%20Details.md#Tangent_Basis) to twist around appropriately. This creates less extreme gradients in the normal map (which reduces shading errors when using a [non-synched](Normal%20Map%20Technical%20Details.md#Synched_Workflow) renderer), and reduces errors introduced by [LODs](LevelOfDetail.md).

- [You're making me hard. Making sense of hard edges, uvs, normal maps and vertex counts](http://www.polycount.com/forum/showthread.php?t=107196) Polycount Forum thread

## Smoothing Tools

- [turboTools](http://www.matthewlichy.com/turboTools.html) for 3ds Max includes a tool to convert UV shell borders into hard edges.
- [TexTools](http://renderhjs.net/textools/) for 3ds Max includes a tool to convert hard edges into UV shell borders. The author also wrote a script to convert UV shell borders into hard edges, see [3dsmax UVW seams to Smoothing Groups?](http://www.polycount.com/forum/showpost.php?p=1105439&postcount=7) Polycount Forum thread.
- [EdgeSmooth](http://www.scriptspot.com/3ds-max/scripts/edgesmooth) for 3ds Max is a tool to convert selected edges into hard edges, acting much like Maya's workflow. However the resulting mesh creates shading errors in some game engines.
- [PolyUnwrapper](http://www.polytools3d.com/polyunwrapper/) (\$) for 3ds Max includes a tool to convert UV shell borders into hard edges.

## Tutorials

[image: Smoothing Groups tutorial for 3ds max by [Ben "poopinmymouth" Mathis](https://wiki.polycount.com/wiki/File:http%3A//poopinmymouth.com).](smoothing_groups.jpg "Smoothing Groups tutorial for 3ds max by Ben "poopinmymouth" Mathis.")  

------------------------------------------------------------------------

[Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique)
