---
source: https://wiki.polycount.com/wiki/Texture_atlas
revision: 8810
revision_date: 2020-06-21T18:51:23Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Texture_atlas?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Texture atlas

A Texture Atlas describes the method of packing many separate textures together into a single texture. Other common names for this are "decal sheet", "packed texture".

Atlases save texture fetches, which can help improve the [frame rate](https://wiki.polycount.com/wiki/FPS).

Each of the textures can be [tiled](Tiling.md) with themselves, just like a regular tiling texture.

The textures can either be cropped out of the atlas by adding more edges to the model and cutting up the [texture coordinates](Texture%20Coordinates.md) (at the expense of increasing the [vertex count](Polygon%20Count.md#Triangle_Count_vs._Vertex_Count)), or the textures can be arranged as [sub-tiles](http://udn.epicgames.com/Three/TerrainAdvancedTextures.html#Texture%20Packing:%20Implementing%20large%20texture%20tile%20sets) and cropped out using a [shader](https://wiki.polycount.com/wiki/Shaders) (at the expense of increasing the shader instructions).

\_\_TOC\_\_

## Atlas Methods

There are two common atlas methods: one divides a single bitmap into multiple sub-maps (this is usually what artists mean when they say "atlas"), the other method packs different grayscale maps into each color channel (this can be called a multimap or [channel packing](https://wiki.polycount.com/wiki/ChannelPacking)). The two methods are not exclusive, they can also be used together in the same bitmap.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Stefan-Morrell_modular-texture.jpg" title="An atlas of sub-maps. Image by Stefan Morrell." width="300" />
<figcaption>An atlas of sub-maps.<br />
Image by <a href="http://stefan-morrell.cgsociety.org/gallery/">Stefan Morrell</a>.</figcaption>
</figure></td>
<td><figure>
<img src="images/SneferTileExplain.jpg" title="Channel packing and sub-maps, in the same texture layout. Image by Tor &quot;Snefer&quot; Frick." width="200" />
<figcaption>Channel packing and sub-maps, in the same texture layout.<br />
Image by <a href="http://www.torfrick.com/">Tor "Snefer" Frick</a>.</figcaption>
</figure></td>
</tr>
<tr class="even">
<td></td>
<td></td>
</tr>
</tbody>
</table>

=== Tutorials ==

- 2016-10-07 [Tiling within subUV or pseudo-volume textures](https://shaderbits.com/blog/tiling-within-subuv-or-volume-textures) - by [Ryan Brucks](https://shaderbits.com/)
- 2015-06-26 [Substance Designer: Creating a texture atlas](https://forum.allegorithmic.com/index.php?topic=5840.0) - by [Wes McDermott](https://www.artstation.com/wesmcdermott)
- 2013-04-08 [How to create UE3/UDK Texture Atlases (tileable)](http://oliverm-h.blogspot.com/2013/04/how-to-create-ue3udk-texture-atlases.html) - by ['mAlkAv!An'](http://oliverm-h.blogspot.com/), using a custom HLSL node to apply separate UVs for texturing vs. mipmapping.
- 2013-04-02 [UDN - Three - TerrainAdvancedTextures - Texture Packing: Implementing large texture tile sets](http://udn.epicgames.com/Three/TerrainAdvancedTextures.html#Texture%20Packing:%20Implementing%20large%20texture%20tile%20sets)
- 2013-04-02 [UDK - how to solve 'frac' artifacts and mipmapping seams](http://forums.epicgames.com/threads/710560-The-WIP-Thread?p=31189949&viewfull=1#post31189949) - how to implement sub-tiles in UDK, and solve seams.
- 2013-03-13 [An easy way to work with separate channels in a "combined texture"](http://www.georgesokol.blogspot.com/2013/03/pro-tip-easy-way-to-work-with-seperate.html) - by [George "gsokol" Sokol](http://www.georgesokol.blogspot.com), using Photoshop's Layer Style to improve the texture editing process for [channel packing](https://wiki.polycount.com/wiki/ChannelPacking).
- 2012-06-07 [The Desert(What can you do with no diffuse maps?)](http://www.polycount.com/forum/showthread.php?t=100388) Polycount forum thread. Vertex blending using multiple [channel packed](https://wiki.polycount.com/wiki/ChannelPacking) modulation textures, in UDK. See also [Ditching Diffuse Maps: A foray into artistic reasoning and technical details behind "procedural" texturing, with practical examples on today's tech](http://artisaverb.info/DitchingDiffuse.html) by [Andrew 'd1ver' Maximov](http://artisaverb.info/).
- 2012-05-28 [UDK The Dunes](http://www.polycount.com/forum/showthread.php?p=1595258#post1595258) Polycount Forum thread. Using two 256x256 textures to texture an entire scene, one as a normal map and the other [channel packed](https://wiki.polycount.com/wiki/ChannelPacking) to store four textures.
- 2012-05-01 [Digital-Tutors: Multi-Tile Texture Workflows Tutorial](http://www.digitaltutors.com/tutorial/688-Multi-Tile-Texture-Workflows) (\$) - by Justin Marshall / Digital Tutors, using UV organization to assign multiple textures to a single character, and how it works in various 3D apps.
- 2011-10-19 [UDK - Material - Multi-UV Changes](http://www.polycount.com/forum/showthread.php?t=90092) - more UDK techniques for sub-tiles.
- 2011-10-09 [An exercise in modular textures - Scifi lab UDK](http://www.polycount.com/forum/showthread.php?t=89682) - by [Tor 'Snefer' Frick](http://www.torfrick.com/), an exercise in extreme texture [channel packing](https://wiki.polycount.com/wiki/ChannelPacking), packing multiple maps into the four channels of a texture file.
- 2011-09-26 [Terrain texture atlas construction](http://mtnphil.wordpress.com/2011/09/26/terrain-texture-atlas-construction/) - how to properly compile sub-tiles into a large texture sheet.
- 2010-12-20 [UV tiling tricks within 0 to 1 space](http://www.polycount.com/forum/showthread.php?t=79374) from the Polycount forum
- 2010-12-17 [Modular Building Workflow](https://www.3dmotive.com/f101001) - (\$) a 3dmotive tutorial by [Tyler Wanlass](http://www.tylerwanlass.com/), covers planning and workflow for modular buildings using Photoshop, 3ds Max, and UDK.
- 2010-11-08 [Work-flow for large texture atlases](http://www.polycount.com/forum/showthread.php?t=78192) from the Polycount forum
- 2010-06-27 [Working with Modular Sets](http://www.philipk.net/tutorials/modular_sets/modular_sets.html) - by [Philip 'PhilipK' Klevestav](http://www.philipk.net), how to design and texture modular sci-fi wall panels.
- 2010-03-25 [Visually Appealing Building Guide](https://www.chrisalbeluhn.com/visually-appealing-building-guide) - by [Christopher Albeluhn](http://www.chrisalbeluhn.com), an excellent breakdown of how to create visual interest with game buildings. [Additional tutorials here](https://www.chrisalbeluhn.com/tutorials/).
- 2008-06-26 [Mod Facade Challenge](http://polycount.com/discussion/54178) - by [Joe 'EarthQuake' Wilson](http://www.linkedin.com/in/earthquake), breaking up a building into modular pieces and designing the texture sheet.
- 2006-11-08 [Creating tiling textures in 3dsmax](http://www.game-artist.net/forums/tutorials/182-step-step-techniques-tiling-textures-3ds-max.html) - by [Chris 'cholden' Holden](http://chrisholden.net/)
- 2006-01-26 [Practical Texture Atlases](http://www.gamasutra.com/view/feature/2530/practical_texture_atlases.php) on Gamasutra by [Ivan-Assen Ivanov](http://www.haemimontgames.com/company/keypeople.html)
- 2005-12-20 [Thirding - Utilizing your texture space for environment work](http://poopinmymouth.com/tutorials/thirding-textures-tip.html) - by [Ben 'poopinmymouth' Mathis](http://poopinmymouth.com/)

## Gutters

When a game model is textured using a single texture sheet, the texture will have typically have UV'd areas ([UV shells](Texture%20Coordinates.md)) and blank areas between them (gutters).

The width of the gutter needs to be wide enough to accommodate how much [EdgePadding](https://wiki.polycount.com/wiki/EdgePadding) you need. This varies depending on how large the texture is and the [texture filtering](Texture%20filtering.md) type used by the game renderer.

## Packing Tools

- 2015-05-17 [Easy Atlas](https://vimeo.com/126382588) uses Photoshop and Maya.
- 2014-09-25 [MapToAtlas](http://www.polycount.com/forum/showthread.php?p=2143621#post2143621) 3ds Max script by [Juan "monster" Martinez](http://www.juantwo.com/)
- [Decent UV Packing Script/Tool?](http://www.polycount.com/forum/showthread.php?t=80723) thread on the Polycount forum
- [Headus UVLayout](http://www.uvlayout.com/index.php?option=com_wrapper&Itemid=98) (\$)
- [UV Master](http://www.pixologic.com/zbrush/features/UV-Master/) script for ZBrush
- [TexTools](http://boards.polycount.net/showthread.php?t=69736) script for 3ds Max
- [Xrayunwrap](http://www.raylightgames.com/xrayunwrap/index.html) (\$) script for 3ds Max
- [Texture Atlas Generator](http://www.scriptspot.com/3ds-max/scripts/texture-atlas-generator) script for 3ds Max (creates an atlas by slicing up the mesh)
- [Normalize UVs Maxscript](http://boards.polycount.net/showthread.php?t=52415) for 3ds Max
- [Texture Atlas Tools](http://developer.nvidia.com/object/texture_atlas_tools.html) by Nvidia

## More Info

- [ChannelPacking](https://wiki.polycount.com/wiki/ChannelPacking)
- [Modular_environments](Modular%20environments.md)
- [MultiTexture](https://wiki.polycount.com/wiki/MultiTexture)
- [TextureCoordinates](https://wiki.polycount.com/wiki/TextureCoordinates)

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique) [Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary)
