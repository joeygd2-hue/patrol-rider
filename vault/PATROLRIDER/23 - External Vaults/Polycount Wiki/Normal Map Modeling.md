---
source: https://wiki.polycount.com/wiki/Normal_Map_Modeling
revision: 9011
revision_date: 2025-11-26T20:51:11Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Normal_Map_Modeling?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Normal Map Modeling

3D models in a game must be edited carefully if you want them to be lit properly with [Normal maps](Normal%20map.md).

[Baking a normal map](Texture%20Baking.md) from a high-resolution model will often look better than one [sampled from a texture](Normal%20map.md#2D_Workflow). The normal map pixels will be recreating the surface angles of the high-poly mesh, resulting in a very believable look.

## Low-Poly Mesh

3D models used in a game have to be optimized to fit within memory and performance limits. You cannot simply use as much detail as you want. The number of vertices you can use per model depends on many factors, see [Polygon Count](Polygon%20Count.md).

### Contiguous Meshes

Use contiguous low-poly meshes to avoid [overlap baking errors](Texture%20Baking.md#Solving_Intersections), to minimize aliased edges in-game, and to optimize the [UV layout](Texture%20Coordinates.md). Explained by Joe "EarthQuake" Wilson in the thread [Question about continuous meshes for low poly bakes](http://polycount.com/discussion/comment/1778918/#Comment_1778918).

<figure>
<img src="https://wiki.polycount.com/wiki/File:3PointStudios_Brink_Maya_ar02_04.jpg" title="This mesh is one continuous mesh chunk for the majority of the asset. Image by Joe &quot;EarthQuake&quot; Wilson." />
<figcaption>This mesh is one continuous mesh chunk for the majority of the asset. Image by <a href="http://www.linkedin.com/in/earthquake">Joe "EarthQuake" Wilson</a>.</figcaption>
</figure>

### Mirroring

Normal maps can be mirrored across a model to create symmetrical details, and save UV space, which allows more detail in the normal map since the texture pixels are smaller on the model.

With [object-space](Normal%20Map%20Technical%20Details.md#Object-space_normal_map) maps, [mirroring requires specific shader support](http://polycount.com/discussion/53986). For [tangent-space](Normal%20Map%20Technical%20Details.md#Tangent-space_normal_map) maps, mirroring typically creates a shading seam, but this can be reduced or hidden altogether, depending on the method used.

#### Typical Mirroring Workflow

1.  Delete the mesh half that will be mirrored.
2.  Arrange the [UVs](Texture%20Coordinates.md) for the remaining model, filling the UV square.
3.  Mirror the model to create a "whole" mesh, welding the mesh vertices along the seam.
4.  Move the mirrored UVs exactly 1 unit (or any whole number) out of the 0-1 UV square.
5.  Bake the normal map.

Sometimes an artist will decide to delete half of a symmetrical model before baking. This is a mistake however because often the vertex normals along the hole will bend towards the hole a bit; there are no faces on the other side to average the normals with. This will create a strong lighting seam in the normal map. It's typically best to use the complete mirrored model to bake the normal map, not just the unique half.

To prevent the mirrored UVs from causing overlaps or baking errors, move the mirrored [UVs](Normal%20Map%20Technical%20Details.md#UV_Coordinates) out of the 0-1 UV space, so only one copy of the non-mirrored UVs is left within the 0-1 square.

<figure>
<img src="https://wiki.polycount.com/wiki/File:Normalmap_uvcoord_offset.jpg" title="Mirrored UVs (in red) are offset 1 unit before baking. Image by Eric Chadwick." />
<figcaption>Mirrored UVs (in red) are offset 1 unit before baking. Image by <a href="http://ericchadwick.com">Eric Chadwick</a>.</figcaption>
</figure>

To avoid texel "leaks" between the UV shells, make sure there's enough [Edge padding](Edge%20padding.md) around each shell, including along the edges of the normal map. None of the UV shells should be touching the edge of the 0-1 UV square, unless they're meant to tile with the other side of the map.

#### Triangulation

Make sure the triangulation is mirrored too. If not, this will cause shading errors because only one side will match the original bake.

<figure>
<img src="https://wiki.polycount.com/wiki/File:OrlandoJones_Triangulation_Error.jpg" title="Non-mirrored triangles cause a shading error. Image by Orlando Jones." />
<figcaption>Non-mirrored triangles cause a shading error. Image by <a href="https://www.artstation.com/artist/orlandojones">Orlando Jones</a>.</figcaption>
</figure>

#### Center Mirroring

If the mirror seam runs along the surface of a continuous mesh, like down the center of a human face for example, then it will probably create a lighting seam.

In Epic Games' [Unreal Engine 3](https://www.unrealengine.com/previous-versions) (UE3) their symmetrical models commonly used centered mirroring. Epic used materials that mix a [DetailMap](https://wiki.polycount.com/wiki/DetailMap) with the normal maps; these seemed to scatter the diffuse/specular lighting and help minimize the obviousness of the mirror seams. For their [Light Mapped](Light%20map.md) models they used [a technique](http://udn.epicgames.com/Three/LightMapUnwrapping.html) that almost completely hid the mirror seam.

<figure>
<img src="https://wiki.polycount.com/wiki/File:Epic_MirroringCicada.jpg" title="In UE3 a center mirror seam is reduced by using a detail normal map. Image by &quot;Epic Games&quot;." />
<figcaption>In UE3 a center mirror seam is reduced by using a detail normal map. Image by "<a href="http://epicgames.com">Epic Games</a>".</figcaption>
</figure>

- [GOW2 normal map seams](http://www.zbrushcentral.com/showpost.php?p=573108&postcount=28) - ZBrushCentral Forum
- [UDK normal map seams](http://utforums.epicgames.com/showthread.php?p=27166791#post27166791) - Epic Games Community Forum

#### Offset Mirroring

Offset mirroring is a method where you move the mirror seam off to one side of the model, so the seam doesn't run exactly down the center. For example with a character's head, the UV seam can go down along the side of the head in front of the ear. The UV shell for the nearest ear can then be mirrored to use the area on the other side of the head.

This avoids the "Rorschach" effect and allows non-symmetrical details, but it still saves texture space because the two sides of the head can be mirrored (they're never seen at the same time anyhow).

Offset mirroring doesn't get rid of the seam, but it does move it off to a place where it can either be less obvious, or where it can be hidden in a natural seam on the model.

#### Flat Color Mirroring

[Tutorial for painting out seams on mirrored tangent-space normal maps](http://www.polycount.com/forum/showthread.php?t=51088) by [warby](http://www.warbeast.de/) solves seams by painting a flat set of normals along the seam, using neutral blue (128,128,255). However it only works along horizontal or vertical UV seams, not across any angled UVs. It also removes any details along the mirror seam, creating blank areas.

#### Element Mirroring

The mirror seam can be avoided completely when it doesn't run directly through any mesh. For example if there's a detached mesh element that runs down the center of the model, this can be uniquely mapped, while the meshes on either side can be mirrors of each other. Whenever the mirrored parts don't share any vertex normals with the non-mirrored parts, there won't be any seams.

<figure>
<img src="https://wiki.polycount.com/wiki/File:normalmap_mirrored-binocs-racer445.jpg" title="The middle part (highlighted in red) uses unique non-mirrored UVs, allowing the mesh on the right to be mirrored without any seams. Image by &quot;racer445&quot;." />
<figcaption>The middle part (highlighted in red) uses unique non-mirrored UVs, allowing the mesh on the right to be mirrored without any seams. Image by <a href="http://http://racer445.com/">"racer445"</a>.</figcaption>
</figure>

### Smoothing Groups & Hard Edges

Each vertex in a mesh has at least one vertex normal. Vertex normals are used to control the direction a triangle will be lit from; if the normal is facing the light the triangle will be fully lit, if facing away from the light the triangle won't be lit.

Each vertex however can have more than one vertex normal. When two triangles have different vertex normals along their shared edge, this creates a shading seam, called a *hard edge* in most modeling tools. 3ds Max uses *Smoothing Groups* to create hard/soft edges, Maya uses *Harden Edge* and *Soften Edge*. These tools create hard and soft edges by splitting and combining the vertex normals.

\[[edges occur where the vertices have multiple normals. Image by [Ben 'poopinmymouth' Mathis ([tutorial here](http://poopinmymouth.com/process/tips/smoothing_groups.jpg))](http://poopinmymouth.com)](File:BenMathis_SmoothingGroups_Excerpt.gif%7CHard)

When a mesh uses all soft normals (a single smoothing group) the lighting has to be interpolated across the extreme differences between the vertex normals. If your renderer doesn't support the same [tangent basis](Normal%20Map%20Technical%20Details.md#Tangent_Basis) that the baker uses, this can produce extreme shading differences across the model, which creates shading artifacts. It is generally best to reduce these extremes when you can because a mismatched renderer can only do so much to counteract it.

Hard edges are usually best where the model already has a natural seam. For example, you can add a hard edge along the rim of a car's wheel well, to prevent the inside of the wheel well from distorting the shading for the outside of the car body. Mechanical models usually need hard edges where ever the surface bends more than about 45 degrees.

For most meshes, the best results usually come from adding hard edges where ever there are UV seams. There are no hard rules however, you must experiment with different approaches to find what works best in your game.

When you use object-space normal maps the vertex normal problem goes away since you're no longer relying on the crude vertex normals of the mesh. An object-space normal map completely ignores vertex normals. Object-space mapping allows you to use all soft edges and no bevels on the low-res mesh, without showing lighting errors.

#### Hard Edge Discussions & Tutorials

- [Maya MEL Script help needed (UV border edges)](http://www.polycount.com/forum/showthread.php?p=2090450#post2090450)
- [You're making me hard. Making sense of hard edges, uvs, normal maps and vertex counts](http://www.polycount.com/forum/showthread.php?t=107196)
- [Normal Maps: Can Somone Explain This "Black Edge" issue](http://www.polycount.com/forum/showthread.php?t=73593)
- [Normal Maps: Can someone explain normals, tangents and split UVs?](http://www.polycount.com/forum/showthread.php?t=73566)
- [3Point Shader Lite - Shader material editor and Quality Mode normalmaps for 3ds Max](http://www.polycount.com/forum/showthread.php?t=72861)
- [Why you should NOT trust 3ds Max's viewport normal-map display!](http://boards.polycount.net/showthread.php?t=68173)
- [XSI - normal mapped cube looks bad](http://www.game-artist.net/forums/support-tech-discussion/10503-xsi-normal-mapped-cube-looks-bad.html)
- [Weird Maya normal map seam/artifact problem](http://www.game-artist.net/forums/support-tech-discussion/11924-weird-maya-normal-map-seam-artifact-problem-am-i-making-simple-mistake.html)
- [Seams in Normals when Creating Tiling Environment Trims and other Tiles](http://boards.polycount.net/showthread.php?p=1080600)
- The tutorial [Normalmaps for the Technical Game Modeler](http://www.svartberg.com/tutorials/article_normalmaps/normalmaps.html) by [Ariel Chai](http://www.svartberg.com) shows how low-poly smoothing can affect the normal map.
- The tutorial: [Modeling High/Low Poly Models for Next Gen Games](http://wiki.polycount.net/3D_Tutorials/Modeling_High-Low_Poly_Models_for_Next_Gen_Games) by [João "Masakari" Costa](http://www.acetylenegames.com/artbymasa/) shows how smoothing affects raycasting.
- The [Beveling section on the Tech-Artists.Org Wiki](http://tech-artists.org/wiki/Beveling) discusses the breaking of normals and smoothing groups in general terms.
- The two-part article [Beautiful, Yet Friendly](http://www.ericchadwick.com/examples/provost/byf2.html#wts) by [Guillaume Provost](http://www.linkedin.com/in/gprovost) explains how smoothing groups and other mesh attributes cause vertices to be duplicated in the game. The vertex count is actually what matters in the game, not the triangle count.
- The Crysis documentation [PolyBump Reference](http://doc.crymod.com/AssetCreation/PolyBumpReference.html) has a section towards the bottom that shows how smoothing affects their baked normal maps.
- The polycount thread [Toying around with normal map approaches](http://boards.polycount.net/showthread.php?t=60694) has a great discussion of how best to use smoothing groups and bevels for better shading.

#### Using Bevels

Bevels/chamfers generally improve the silhouette of the model, and can also help reflect specular highlights better.

However bevels tend to produce long thin triangles, which slow down the in-game rendering of your model. Real-time renderers have trouble rendering long thin triangles because they create a lot of sub-pixel areas to render.

Bevels also balloon the vertex count, which can increase the transform cost and memory usage. Hard edges increase the vertex count too, but not when the edge also shares a seam in UV space. For a good explanation of the vertex count issue, see [Beautiful, Yet Friendly](http://www.ericchadwick.com/examples/provost/byf2.html#wts).

Using hard edges with matching UV shells tends to give better performance and better cosmetic results than using bevels. However there are differing opinions on this, see the Polycount thread "[Maya transfer maps help](http://boards.polycount.net/showthread.php?t=71760)".

#### Edited Vertex Normals

If you use bevels the shading will be improved by editing the [VertexNormals](VertexNormal.md) so the larger flat surfaces have perpendicular normals. The vertex normals are then forced to blend across the smaller bevel faces, instead of across the larger faces. See the Polycount thread [Superspecular soft edges tutorial chapter 1](http://boards.polycount.net/showthread.php?t=66139).

<figure>
<img src="images/Oliverio_bevel_normals.gif" title="Bending normals on bevelled models, from the tutorial Shading techniques Superspecular soft edges. Image by Paolo Oliverio." />
<figcaption>Bending normals on bevelled models, from the tutorial <a href="http://deadlineproof.com/model-shading-techniques-soft-edge-superspecular/">Shading techniques Superspecular soft edges</a>. Image by <a href="http://deadlineproof.com/">Paolo Oliverio</a>.</figcaption>
</figure>

## Level of Detail Models

A **L**evel **o**f **D**etail model ([LOD](https://wiki.polycount.com/wiki/LOD)) is a lower-resolution version of a game model. Using a normal map with LODs may introduce seams.

- [You're making me hard. Making sense of hard edges, uvs, normal maps and vertex counts](http://www.polycount.com/forum/showthread.php?t=107196)
- [3Point Shader - LODs and tangent-space maps](http://www.polycount.com/forum/showthread.php?p=1216945#post1216945).

## Modeling The High-Poly Mesh

[Subdivision Surface Modeling](Subdivision%20Surface%20Modeling.md) and [DigitalSculpting](https://wiki.polycount.com/wiki/DigitalSculpting) are the techniques most often used for modeling a normal map.

Some artists prefer to model the in-game mesh first, other artists prefer to model the high-res mesh first, and others start somewhere in the middle. The modeling order is ultimately a personal choice though, all three methods can produce excellent results:

- Build the in-game model, then up-res it and sculpt it.
- Build and sculpt a high resolution model, then build a new in-game model around that.
- Build a basemesh model, up-res and sculpt it, then step down a few levels of detail and use that as a base for building a better in-game mesh.

If the in-game mesh is started from one of the subdivision levels of the basemesh sculpt, various edge loops can be collapsed or new edges can be cut to add/remove detail as necessary.

### Round Shapes

The closer in shape the low-poly mesh is to the high-poly mesh, the better the normal map will be. See the Polycount Forum thread [Understanding averaged normals and ray projection/Who put waviness in my normal map?](http://www.polycount.com/forum/showthread.php?t=81154).

<figure>
<img src="https://wiki.polycount.com/wiki/File:wavy_barreltest_04.jpg" title="Adjusting topology to avoid distortion, from the Polycount Forum thread Understanding averaged normals and ray projection/Who put waviness in my normal map? Image by Joe &quot;EarthQuake&quot; Wilson." />
<figcaption>Adjusting topology to avoid distortion, from the Polycount Forum thread <a href="http://www.polycount.com/forum/showthread.php?t=81154">Understanding averaged normals and ray projection/Who put waviness in my normal map?</a> Image by <a href="http://www.linkedin.com/in/earthquake">Joe "EarthQuake" Wilson</a>.</figcaption>
</figure>

### Edge Thickness

<figure>
<img src="https://wiki.polycount.com/wiki/File:normal_edge_thickness.jpg" title="When creating edges of the Highpoly, sometimes you&#39;ll need to make them rounded than in real life to work better at the size they will be seen. Image by Evan &quot;racer445&quot; Herbert." />
<figcaption>When creating edges of the Highpoly, sometimes you'll need to make them rounded than in real life to<br />
work better at the size they will be seen. Image by <a href="https://racer445.artstation.com/resume">Evan "racer445" Herbert</a>.</figcaption>
</figure>

### Floating Geometry

\[\[<File:FloatingGeo.jpg%7CNormal> map stores the direction the surface is facing rather than real depth information, thus allowing to save time using floating geometry. To correctly bake [Ambient occlusion map](Ambient%20occlusion%20map.md)

See also [Modeling High/Low Poly Models for Next Gen Games](https://wiki.polycount.com/wiki/3DTutorials/Modeling_High-Low_Poly_Models_for_Next_Gen_Games) by [João "Masakari" Costa](http://www.acetylenegames.com/artbymasa/)

### Sloped Extrusions

<figure>
<img src="https://wiki.polycount.com/wiki/File:normal_slopes_hatred.jpg" title="Extrusions on the high-poly model should be sloped to make a better normal map. Image by Krzysztof &quot;Hatred&quot; Dolas." />
<figcaption>Extrusions on the high-poly model should be sloped to make a better normal map. Image by <a href="http://www.hatred.gameartisans.org/">Krzysztof "Hatred" Dolas</a>.</figcaption>
</figure>

### mental ray Round Corners Bump

The mental ray renderer offers an automatic bevel rendering effect called Round Corners Bump that can be baked into a normal map. This is available in 3ds Max, Maya, and XSI. See [Zero Effort Beveling for normal maps](http://boards.polycount.net/showthread.php?t=71995) - by [Robert "r_fletch_r" Fletcher](http://boards.polycount.net/member.php?u=31662).

[Jeff Patton](http://jeffpatton.net/) posted about [how to expose Round Corners Bump](http://jeffpatton.cgsociety.org/blog/archive/2007/10/) in 3ds Max so you can use it in other materials.

[Michael "cryrid" Taylor](http://cryrid.com/art/) posted a tutorial about how to use [Round Corners in XSI](http://cryrid.com/images/temp/XSI/zeroeffort_bevels.jpg).

------------------------------------------------------------------------

[Category:TextureTypes](https://wiki.polycount.com/wiki/Category%3ATextureTypes) [Category:Bump map](https://wiki.polycount.com/wiki/Category%3ABump_map) [Category:Topology](https://wiki.polycount.com/wiki/Category%3ATopology)
