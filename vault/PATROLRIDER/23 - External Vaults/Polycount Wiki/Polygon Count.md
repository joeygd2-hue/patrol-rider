---
source: https://wiki.polycount.com/wiki/Polygon_Count
revision: 8907
revision_date: 2021-09-01T19:45:16Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Polygon_Count?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Polygon Count

The two common measurements of a game model's "cost" are polygon count and vertex count. Polygon is interchangeable with triangle in these measurements, as GPUs only see vertices and triangles, not 4+ sided polygons. Depending on the use, a game model may stretch anywhere from 2 triangles for a billboard, to 40,000+ triangles for a complex character.

## Polygons Vs. Triangles

When a game artist talks about the poly count of a model, they really mean the triangle count. Games use triangles not polygons because most modern graphic hardware is built to accelerate the rendering of triangles.

The polygon count that's reported in a modeling app is always misleading, because the triangle count is higher. Polygons are always converted into triangles when loaded in a game engine. If you're using a polygon counting tool in your modeling app, it's best to switch it to count triangles so you're using the same counting method everyone else is using.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Triangles.jpg" title="triangles.jpg" />
<figcaption>triangles.jpg</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>Image by <a href="http://cryrid.com/art">Michael "cryrid" Taylor</a></p></td>
</tr>
</tbody>
</table>

When a model is exported to a game engine, the polygons are all converted into triangles automatically. However different tools will create different triangle layouts within those polygons. A quad can end up either as a "ridge" or as a "valley" depending on how it's triangulated. Artists need to carefully examine a new model in the game engine to see if the triangle edges are turned the way they wish. If not, specific polygons can then be triangulated manually.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Ridge_valley.gif" title="ridge_valley.gif" />
<figcaption>ridge_valley.gif</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>Image by <a href="http://ericchadwick.com">Eric Chadwick</a></p></td>
</tr>
</tbody>
</table>

When using a [NormalMap](https://wiki.polycount.com/wiki/NormalMap) some tools may require an artist to convert the model into all triangles before baking. If the triangles are flipped differently when the model is exported than they were when the normal map was baked, this can cause the final normal-mapped lighting to zig-zag across the model. Triangulating before baking will solve this.

Polygons have a useful purpose for game artists. A model made of mostly four-sided polygons (quads) will work well with edge-loop selection & transform methods that speed up modeling (see [Topology](Topology.md)). This makes it easier to judge the "flow" of a model, and to weight a skinned model to its bones. Artists try to preserve these polygons in their models as long as possible.

## Triangle Count vs. Vertex Count

Vertex count is ultimately more important for performance and memory than the triangle count, but for historical reasons artists more commonly use triangle count as a performance measurement.

On the most basic level, the triangle count and the vertex count can be similar if the all the triangles are connected to one another. 1 triangle uses 3 vertices, 2 triangles use 4 vertices, 3 triangles use 5 vertices, 4 triangles use 6 vertices and so on.

However, seams in UVs, changes to shading/smoothing groups, and material changes from triangle to triangle... are all treated as a physical break in the model's surface, when the model is rendered by the game. The vertices must be duplicated at these breaks, so the model can be sent in renderable chunks to the graphics card.

Overuse of smoothing groups, over-splittage of UVs, too many material assignments (and too much misalignment of these three properties), all of these lead to a much larger vertex count. This can stress the transform stages for the model, slowing performance. It can also increase the memory cost for the mesh because there are more vertices to send and store.

### Tools for Counting Vertices

Because vertices are duplicated for in-game rendering, most 3D modeling tools don't give you the correct vertex count. They only count mesh vertices.

You can use the UV vertex count as a rough guide. However, artists shouldn't worry too much about calculating exact vertex counts, simply go for common sense and don't be wasteful.

- [Gamefomizer](http://jokermartini.com/gamefomizer/) by [John Martini](http://jokermartini.com) - a tool for 3ds Max which calculates the in-game vertex count.
- [UberVertCount](http://www.ericchadwick.com/examples/files/HaywoodTools-UberVertCount.mcr) by [James "FatAssasin" Haywood](http://www.jhaywood.com/) - a tool for 3ds Max which calculates the in-game vertex count.
- [mel script for Maya](http://www.polycount.com/forum/showthread.php?p=934301#post934301) by [Paul "MoP" Greveson](http://www.ldaustinart.com/paul/) - a tool for Maya which calculates the in-game vertex count. Perhaps he'll be able to share it at some point. :)

## Typical Triangle Counts

The typical triangle count for a game mesh depends on many factors. Here are some examples, but the best bet is to ask your Lead Artist or Lead Programmer what should be used for each asset.

- [Poly Count Rules of Thumb - Full Chart](http://polycount.com/discussion/187926/poly-count-rules-of-thumb-full-chart) Polycount Forum thread.
- [Polycounts in next gen games thread!](http://www.polycount.com/forum/showthread.php?t=141061) Polycount Forum thread. Triangle counts for 2013-2015 games, both characters and environments. Read the replies for various important considerations.
- [Historical Poly Counts](http://www.gameartisans.org/forums/threads/23520-Historical-Poly-Counts) GameArtisans Forum thread. Triangle counts for various 1997-2010 games.
- [Triangle counts for assets from various videogames](http://www.polycount.com/forum/showthread.php?t=126662) Polycount Forum thread. Triangle counts for models in more than 130 games, in alphabetical order.
- [Low Poly Hardware Specs](http://www.polycount.com/forum/showthread.php?t=40563) Polycount Forum thread. Maximum triangles, texture specs, and rendering features for popular handheld and mobile hardware.
- [Yes, but how many polygons? (Beyond3D Forum)](http://forum.beyond3d.com/showthread.php?t=43975). Even more specifics for console and PC games.
- [Yes, but how many polygons?](http://www.rsart.co.uk/2007/08/27/yes-but-how-many-polygons/) by [Rick Stirling](http://www.rsart.co.uk). Triangle counts & texture sizes used in some of the popular console and PC games.
- [How many polygons in a piece of string?](http://www.rsart.co.uk/2006/11/20/how-many-polygons-in-a-piece-of-string/)" by [Rick Stirling](http://www.rsart.co.uk)

Note: Vertex count is actually a more accurate gauge of performance, see above [Triangle Count vs. Vertex Count](Polygon%20Count.md#Triangle_Count_vs._Vertex_Count).

## Articles About Performance

- [Too much optimization (do polygon counts really matter?)](http://www.polycount.com/forum/showthread.php?t=50588) from the Polycount forum. Discussion about the diminishing returns of optimizing meshes for most games.
- [\# of sides on a barrel](http://www.polycount.com/forum/showthread.php?t=69183) from the Polycount forum. Discussion about how many sides to add to rounded meshes in a game.
- [Beautiful, Yet Friendly Part 1: Stop Hitting the Bottleneck](http://www.ericchadwick.com/examples/provost/byf1.html) article by Guillaume Provost. Typical performance issues in game engines, and how the artwork affects them.
- [Beautiful, Yet Friendly Part 2: Maximizing Efficiency](http://www.ericchadwick.com/examples/provost/byf2.html) article by Guillaume Provost. The article continues with tips on how to create efficient meshes.
- [Framerate Optimization Tips](Framerate%20Optimization%20Tips.md) from [Soenke Christian 'warby' Seidel](http://www.warbeast.de/). A rundown of the best methods for improving the framerate for your game art.

------------------------------------------------------------------------

[Category:CharacterModeling](https://wiki.polycount.com/wiki/Category%3ACharacterModeling) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:Rendering](https://wiki.polycount.com/wiki/Category%3ARendering) [Category:Topology](https://wiki.polycount.com/wiki/Category%3ATopology) [Category:Environment](https://wiki.polycount.com/wiki/Category%3AEnvironment) [Category:Character](https://wiki.polycount.com/wiki/Category%3ACharacter) [Category:Props](https://wiki.polycount.com/wiki/Category%3AProps)
