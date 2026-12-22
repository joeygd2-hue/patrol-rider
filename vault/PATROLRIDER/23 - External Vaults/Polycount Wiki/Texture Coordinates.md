---
source: https://wiki.polycount.com/wiki/Texture_Coordinates
revision: 8986
revision_date: 2025-05-30T22:03:33Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Texture_Coordinates?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Texture Coordinates

Texture coordinates, also called UVs, are pairs of numbers stored in the vertices of a mesh.

These numbers are often used to stretch a 2D texture onto a 3D mesh, but they can be used for other things like coloring the mesh (see [Vertex color](Vertex%20color.md)), controlling the flow across the surface (see [Flow map](https://wiki.polycount.com/wiki/Flow_map)), etc.

Game engines commonly use two texture coordinates, U and V, for mapping the width and height of a texture. A third axis W can also be used for depth if you are using a 3D volume texture, but usually this coordinate is removed for efficiency.

Texture coordinates are measured in a scale of 0.0 to 1.0, with 0.0 and 1.0 at opposite sides of the texture. When a model has a UV distance greater than 1 (for example, UV goes from -1 to 2) then the texture will tile across the model.

These numbers are usually hidden from the artist, replaced by helpful visual representations of how the textures are projected. Planes, cylinders and spheres help the artist align the textures in a visual way, but it helps to know that games only see the UV numbers that these shapes create.

## UV Best Practices

UVs for game art are not just about cramming things into a single sheet; they are also and just as importantly about:

\- Making the UVs human-readable so that another artist can take care of the texturing. Meaning, orienting the islands the right way up and grouping parts in a way that makes them as instantly identifiable as possible.

\- Furthermore, orienting the various panels vertically and horizontally allows for maximum clarity of decals and graphics since they would then naturally follow the orientation of pixels.

\- Taking into account the fact that the asset needs to behave well when down-sampled. Therefore having the appropriate amount of padding around the islands.

Here are some examples extracted from MGS4 (Raiden, Raven, Wolf), Overwatch (Tracer, WidowMaker, Vampire Reaper), Valorant, Zenless Zone Zero, Deadlock, and Arms. These span over 3 generations of hardware, showing that things really haven't changed at all over the last 10+ years or so besides the generational increases in texture resolution.

[image: Example UV layouts extracted from various games.  
Image by [Pior "pior" Oberson](https://wiki.polycount.com/wiki/File:https%3A//polycount.com/profile/pior) from the Polycount thread [UV layout](https://polycount.com/discussion/comment/2800601/#Comment_2800601).](example-uv-layouts.jpg "Example UV layouts extracted from various games. Image by Pior "pior" Oberson from the Polycount thread UV layout.")  
While automatic packing can have its uses, it definitely takes a backseat in favor of the above factors in practice.

If two applicants had superficially similar portfolios but one used automatic packing on everything while the other showed care for manual UVs, the preference would go for the one demonstrating manual UVs as it tends to mean that the artist has more production experience under their belt.

## UV Tutorials & Threads

For better LODs, straighten the perimeter edges of the UV shells. Dents or protrusions along an optimized edge are more likely to create visible seams. The edges don't have to be 90°, diagonal is fine, but the longer and straighter the edges, the better the model can avoid artifacts during reduction.

[image: [UV Straightening and its perks on LOD generation](https://wiki.polycount.com/wiki/File:https%3A//polycount.com/discussion/235489/uv-straightening-and-its-perks-on-lod-generation) from the Polycount Forum.](uv-straightening.png "UV Straightening and its perks on LOD generation from the Polycount Forum.")  

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Skankerzero_uv_mapping_thoughts_p1of4.png" title="skankerzero_uv_mapping_thoughts_p1of4.png" />
<figcaption>skankerzero_uv_mapping_thoughts_p1of4.png</figcaption>
</figure></td>
<td><figure>
<img src="images/Skankerzero_uv_mapping_thoughts_p2of4.png" title="skankerzero_uv_mapping_thoughts_p2of4.png" />
<figcaption>skankerzero_uv_mapping_thoughts_p2of4.png</figcaption>
</figure></td>
<td><figure>
<img src="images/Skankerzero_uv_mapping_thoughts_p3of4.png" title="skankerzero_uv_mapping_thoughts_p3of4.png" />
<figcaption>skankerzero_uv_mapping_thoughts_p3of4.png</figcaption>
</figure></td>
<td><figure>
<img src="images/Skankerzero_uv_mapping_thoughts_p4of4.png" title="skankerzero_uv_mapping_thoughts_p4of4.png" />
<figcaption>skankerzero_uv_mapping_thoughts_p4of4.png</figcaption>
</figure></td>
</tr>
<tr class="even">
<td colspan="4" style="color:grey;"><p>UV mapping thought process. Images by <a href="http://www.skankerzero.com/">Jesse "skankerzero" Sosa</a>.</p></td>
</tr>
</tbody>
</table>

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Uvtut_3dprojectionnetwork.jpg" title="An automated UV projection network in Maya. Image by Paul &quot;prolow&quot; Lohman." />
<figcaption>An automated UV projection network in Maya.<br />
Image by <a href="http://technicalartlead.blogspot.com">Paul "prolow" Lohman</a>.</figcaption>
</figure></td>
<td><figure>
<img src="images/CarlosMontero_UVChannel2_3dsmax.jpg" title="How to edit multiple UV channels in 3ds Max. Image by Carlos &quot;cman2k&quot; Montero." />
<figcaption>How to edit multiple UV channels in 3ds Max.<br />
Image by <a href="http://carlosmontero.com">Carlos "cman2k" Montero</a>.</figcaption>
</figure></td>
</tr>
</tbody>
</table>

- [Head Unwrapping-Methods](http://polycount.com/discussion/200889/head-unwrapping-methods) Polycount Forum thread.
- [What is your prefeered UV unwrapping application?](http://polycount.com/discussion/175293/what-is-your-prefeered-uv-unwrapping-application/p1) Polycount Forum thread.
- [Do we really need to be Uv mapping in 2015?](http://polycount.com/discussion/156034/do-we-really-need-to-be-uv-mapping-in-2015/p1) Polycount Forum thread.
- [Seamless UVs for baking procedural textures in 3ds Max](http://polycount.com/discussion/comment/2287027/#Comment_2287027) by [Howard Day](http://www.hedfiles.net/).
- [UV Unwrapping Best Practice Factors & Priorities](http://polycount.com/discussion/85675/uv-unwrapping-best-practice-factors-priorities) Polycount Forum thread.
- [3DS Max - UVing complex objects](http://polycount.com/discussion/134749/3ds-max-uving-complex-objects/p1) Polycount Forum thread, UVs for complex cylindrical-shaped meshes.
- [Best techniques for packing UV’s](http://polycount.com/discussion/133646/best-techniques-for-packing-uv%C2%92s/p1) Polycount Forum thread.
- [An Introduction To UVMapping In 3d Studio Max](http://cgi.tutsplus.com/series/an-introduction-to-uvmapping-in-3d-studio-max--cg-30940) by Ben Tate.
- [UV Theory](http://polycount.com/discussion/70378/uv-theory/p1) Polycount forum thread, how to plan good UVs.
- [As it turns out, we all suck at unwrapping?](http://polycount.com/discussion/80947/as-it-turns-out-we-all-suck-at-unwrapping/p1) Polycount forum thread.
- [Step-by-Step Techniques for Tiling Textures in 3ds Max](http://www.game-artist.net/forums/showthread.php?t=182) - by Chris Holden, how to make [Texture atlases](Texture%20atlas.md).
- [Organic rock UV seams](http://polycount.com/discussion/82546/organic-rock-uv-seams/p1) Polycount forum thread, how to create good UVs for spheroids.
- [Unwrapping a sphere](http://polycount.com/discussion/69961/unwrapping-a-sphere/p1) Polycount forum thread, good methods for UVing spheres. For sphere modeling tips see [SphereTopology](https://wiki.polycount.com/wiki/SphereTopology).
- [First-Person Weapon UVs](https://wiki.polycount.com/wiki/FirstPersonWeaponUV) by [Joe 'EarthQuake' Wilson](http://www.linkedin.com/in/earthquake), good weapon UVs.
- [Maya / Mudbox: Street Cop Workflow](https://web.archive.org/web/20111115114324/http://www.cgsharpe.com/?p=55) by [Mashru Mishu](http://www.fx81.com/), good character UVs.
- [What's an 8-sided tiled texture ?](http://polycount.com/discussion/80898/whats-an-8-sided-tiled-texture/p1) Polycount forum thread, how to edit textures so you can rotate and mirror them on adjacent polygons without seams.
- [Light map#Light_Map_Texture_Coordinates](Light%20map.md#Light_Map_Texture_Coordinates)
- [Texture atlas](Texture%20atlas.md)

## UV Address Modes

![](images/Opengl_clamping.png) Image by [Open.GL](https://open.gl/textures).

There are four common methods for controlling how a texture is rendered when the UVs go beyond the 0-1 square. These methods can be chosen with a [Shader](https://wiki.polycount.com/wiki/Shader).

- Repeat or Wrap is usually the default. The texture will tile.
- Mirror causes the texture to be flipped along each edge. Mirror has a tendency to create Rorschach/butterfly artifacts, but can be useful in certain situations like fences or railings.
- Clamp causes the edge pixels to stretch outwards beyond the edges of the texture. Clamp is great for use with [Cubemaps](https://wiki.polycount.com/wiki/Cubemap), since when the texture is [filtered](Texture%20filtering.md) you don't want seams to appear along the edges of each cube face.
- Border causes a solid color to appear outside the edge of the texture. Border is good for use with [Decals](Decal.md), since you don't want the edges to tile and cause rendering seams.

[UDIM](https://wiki.polycount.com/wiki/UDIM) is another address method, not used in games. UDIM allows multiple textures to be used by a single model, by offsetting the textures in whole units across UV space. UDIM is useful for texturing in television and film to increase the number of textures per model in a logical and uniform way.

Usually a single texture pattern is tiled by UV'ing the model outside the 0-1 square. However, multiple tiling textures can be arranged in a [Texture atlas](Texture%20atlas.md) as [sub-tiles](http://udn.epicgames.com/Three/TerrainAdvancedTextures.html#Texture%20Packing:%20Implementing%20large%20texture%20tile%20sets) and cropped out using a [shader](https://wiki.polycount.com/wiki/Shaders). The shader for this is more expensive than traditional texture tiling, but can be used if you are limited by the number of textures you can use.

## UV Tools

### Standalone

A standalone tool is one which is not directly integrated into another 3D package.

[IPackThat](http://store.steampowered.com/app/363020) by ["\[PB\]Snoelk"](http://www.pluto13.de/index.php?navtarget=1&lang=en)

:\* [UV Packer IPackThat](http://polycount.com/discussion/145328) Polycount Forum thread

:\* [IPackThat MODO script](http://polycount.com/discussion/155057) Polycount Forum thread

[RoadKill](http://www.pullin-shapes.co.uk/page8.htm) by Francis O'Brien

[UVLayout](https://www.uvlayout.com/) by Headus

### 3ds Max

- [TexTools](http://polycount.com/discussion/69736/textools-3-0/p1)
- [PolyUnwrapper](http://www.polytools3d.com/polyunwrapper/index.html)
- [Texture Atlas Generator](http://www.scriptspot.com/3ds-max/scripts/texture-atlas-generator)
- [turboTools](http://polycount.com/discussion/71073/turbotools-v1)
- [Normalize UVs Maxscipt](http://polycount.com/discussion/52415/normalize-uvs-maxscript/p1)
- [LCSM Unwrap](http://www.luxinia.de/index.php/ArtTools/3dsmax)
- [3ds Max Bridge to Headus UV Layout](http://polycount.com/discussion/72045/headus-uv-layout-max-bridge/p1)
- [3ds Max Bridge to Roadkill](http://polycount.com/discussion/71230/roadkill-3dsmax-2009-2010-script-updated/p1)
- [morphMap](http://users.skynet.be/arketip/arketip_morphMapENG.htm)

### Maya

- [Castor Lee's Auto UV Mapper](http://www.castorlee.com/maya-tools/auto-uv-mapper)
- [Maya Bridge to Headus UV Layout](http://www.headus.com/phpbb/viewtopic.php?t=394)
- [Nightshade UV Editor](http://polycount.com/discussion/105380/nightshade-uv-editor-maya-script/p1)
- [Texturing Scripts on CreativeCrash.com](http://www.creativecrash.com/maya/downloads/scripts-plugins/texturing/c/)
- [UVDeluxe](http://www.creativecrash.com/maya/script/uvdeluxe)

### Softimage / XSI

- [Softimage Bridge to Headus UV Layout](http://www.sshadows2005.narod.ru/main/programming/softimage/headusuvlayout.htm)
- [Texturing Scripts on CreativeCrash.com](http://www.creativecrash.com/xsi/downloads/scripts-plugins/texturing/c/)

## UV Map Grids

The grid is a texture to use while unwrapping a mesh. Sometimes called a custom UV map template, a UV checker, or a test grid.

Good things to have in a UV map grid:

- A large checker grid to see large distortions.
- A fine per-pixel grid to see small distortions.
- Circles help with solving distortion, as it's easier for the human eye to see when a circle is distorted than a square.
- Unique colors across the map, to see where the UV is tiling.
- Letters and/or numbers to see when the UV is reversed.
- Letters and/or numbers to see where a mesh feature is located in UV space.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Uvrefmap_circles_letters.jpg" title="uvrefmap_circles_letters.jpg" />
<figcaption>uvrefmap_circles_letters.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_circles.jpg" title="uvrefmap_circles.jpg" />
<figcaption>uvrefmap_circles.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_checker_green.gif" title="uvrefmap_checker_green.gif" />
<figcaption>uvrefmap_checker_green.gif</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_circles_noise.jpg" title="uvrefmap_circles_noise.jpg" />
<figcaption>uvrefmap_circles_noise.jpg</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Uvrefmap_circlesgreen_noise.jpg" title="uvrefmap_circlesgreen_noise.jpg" />
<figcaption>uvrefmap_circlesgreen_noise.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_circlessquares.jpg" title="uvrefmap_circlessquares.jpg" />
<figcaption>uvrefmap_circlessquares.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_nvidia_greengrid.jpg" title="uvrefmap_nvidia_greengrid.jpg" />
<figcaption>uvrefmap_nvidia_greengrid.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_util-mark1.jpg" title="uvrefmap_util-mark1.jpg" />
<figcaption>uvrefmap_util-mark1.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><figure>
<img src="images/Muse_uv_01-01-1024x1024.jpg" title="muse_uv_01-01-1024x1024.jpg" />
<figcaption>muse_uv_01-01-1024x1024.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_blender.jpg" title="uvrefmap_blender.jpg" />
<figcaption>uvrefmap_blender.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_checkeredmap.jpg" title="uvrefmap_checkeredmap.jpg" />
<figcaption>uvrefmap_checkeredmap.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_checker_util-mark.jpg" title="uvrefmap_checker_util-mark.jpg" />
<figcaption>uvrefmap_checker_util-mark.jpg</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Uvrefmap_grid_large.jpg" title="uvrefmap_grid_large.jpg" />
<figcaption>uvrefmap_grid_large.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_grid_small.jpg" title="uvrefmap_grid_small.jpg" />
<figcaption>uvrefmap_grid_small.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_blackwhite.jpg" title="uvrefmap_blackwhite.jpg" />
<figcaption>uvrefmap_blackwhite.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Uvrefmap_HarlequiN_grid.jpg" title="uvrefmap_HarlequiN_grid.jpg" />
<figcaption>uvrefmap_HarlequiN_grid.jpg</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td><figure>
<img src="images/Uv_mapping_grid_by_cymae.jpg" title="uv_mapping_grid_by_cymae.jpg" />
<figcaption>uv_mapping_grid_by_cymae.jpg</figcaption>
</figure></td>
<td></td>
<td></td>
<td></td>
</tr>
</tbody>
</table>

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing) [Category:EnvironmentTexturing](https://wiki.polycount.com/wiki/Category%3AEnvironmentTexturing) [Category:CharacterTexturing](https://wiki.polycount.com/wiki/Category%3ACharacterTexturing) [Category:PropsTexturing](https://wiki.polycount.com/wiki/Category%3APropsTexturing) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique) [Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary)
