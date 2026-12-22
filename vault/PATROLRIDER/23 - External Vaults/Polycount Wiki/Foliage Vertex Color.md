---
source: https://wiki.polycount.com/wiki/Foliage_Vertex_Color
revision: 6848
revision_date: 2015-08-12T16:51:57Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Foliage_Vertex_Color?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Foliage Vertex Color

[Vertex color](Vertex%20color.md) can be used to add fake lighting to flat [Foliage](https://wiki.polycount.com/wiki/Foliage) meshes to create the illusion of a softly-lit foliage volume.

Foliage meshes in game are usually made using flat planes with a [transparent](https://wiki.polycount.com/wiki/TransparencyMap) texture containing a bunch of leaves (or grass blades). These textures are used instead of modeling each leaf or blade of grass discretely, because the complex geometry renders slowly and also greatly increases the memory cost for the model.

But flat planes generally do not shade very well when lit, so foliage models are often rendered in-game without any lighting (see [Emissive](https://wiki.polycount.com/wiki/EmissiveMap)). If lighting is an option however, editing the [vertex normals](VertexNormal.md) is one way to get better lighting.

<figure>
<img src="images/VertexColor_Tree.gif" title=" Vertex color can be used to add volume to unlit foliage geometry. Image by Eric Chadwick " />
<figcaption> <a href="Vertex_color" title="wikilink">Vertex color</a> can be used to add volume to unlit foliage geometry.<br />
<span style="font-size: smaller">Image by <a href="http://ericchadwick.com">Eric Chadwick</a> </figcaption>
</figure>

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing)
