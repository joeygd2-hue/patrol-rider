---
source: https://wiki.polycount.com/wiki/Light_map
revision: 5996
revision_date: 2015-03-14T17:20:09Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Light_map?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Light map

# Light Map

A texture that stores pre-rendered lighting, because dynamic real-time lighting typically doesn't look as nice and can be a performance hog.

Because the light map lighting is baked ahead of time the artist can use a non-real-time lighting techniques like radiosity, which can take many minutes to render. This allows the surfaces to receive bounce lighting, soft shadowing, color bleeding, etc., for a very realistic-looking result.

<img src="images/Lightmap_samavan-ishuriken.jpg" title="Multiply light mapping for the iPhone, original size. Image by Thomas &quot;sama.van&quot; Varoux." width="600" alt="Multiply light mapping for the iPhone, original size. Image by Thomas &quot;sama.van&quot; Varoux." />  
Traditionally, light maps store the color and brightness of pre-baked lighting. The [Diffuse map](https://wiki.polycount.com/wiki/Diffuse_map) is applied to the mesh with no lighting (like an [Emissive map](https://wiki.polycount.com/wiki/Emissive_map)), and the light map is then multiplied against it, darkening the diffuse where the light map has shadows.

Because the light map is multiplicative, this can only darken the surface.

However, an over-multiply technique can be used instead to get an "over-exposed" look, where the light map is multiplied two or more times. If it is multiplied 2x this means middle-gray will cause the diffuse map to render at its regular intensity, while brighter light map values will cause over-brightening, and darker values will still darken the color map. If multiplied 4x then 1/4 gray becomes the middle value.

<img src="images/20110422_multiply4x.jpg" title="Multiplying vertex color onto a texture, using a 4x multiply shader to over-brighten. This example uses vertex color, but a light map could easily be used instead. Image by Eric Chadwick." width="600" alt="Multiplying vertex color onto a texture, using a 4x multiply shader to over-brighten. This example uses vertex color, but a light map could easily be used instead. Image by Eric Chadwick." />  
Another type of light mapping called [Radiosity Normal Mapping](https://wiki.polycount.com/wiki/Radiosity_normal_map) or Directional Light Mapping is where the light is stored as directions in order to combine it with normal maps to create the appearance of higher-frequency light mapping. For more information see the [Lightmaps: tech pros and cons](http://www.polycount.com/forum/showthread.php?t=76554) thread on Polycount.

## Light Map Texture Coordinates

Typically a light map requires each mesh to have a second set of UV texture coordinates, where every surface that will receive lighting needs to have its own unique space within the 0-1 UV square.

To help reduce the number of rendering batches, it is best to combine a bunch of meshes together into the same light map, giving each mesh its own UV space as needed. Often a game level is divided up into a sequence of light maps, each covering either a geographic area or a combination of props used throughout the level.

Some people create the light map UVs with an automatic unwrap & pack algorithm. Automatic unwrapping is faster and easier to create but it tends to waste more texture space, so the light map pixels end up larger on the model, the lighting is more blurry.

Time-permitting, for the best results it is best to start with a copy of the texture UVs (if they're good), unmirror any mirrored parts that need unique lighting, un-overlap any overlaps that need unique lighting, and scale up the UVs for areas that need greater lighting detail. Then pack them all into the 0-1 UV square with appropriate [Edge padding](Edge%20padding.md) space between the UVs.

When an artist manually tunes the UVs by overlapping/mirroring parts they know will receive identical lighting, and scaling up areas that have higher-frequency shadows, this allows the light map to have a higher apparent texture resolution. If overlaps are used, they should be moved at least 1 unit outside the UV square to avoid rendering errors when the lighting is baked.

## More Information

- [Bake HDR information in one RGB image - Polycount Forum](http://www.polycount.com/forum/showthread.php?t=133193)
- [Lightmaps: tech pros and cons](http://www.polycount.com/forum/showthread.php?t=76554) thread on Polycount
- [how to unwrap uv's for lightmaping purposes?](http://boards.polycount.net/showthread.php?t=72455) thread on Polycount
- [Unreal Developer Kit - lightmaps](http://boards.polycount.net/showthread.php?p=1098043#post1098043) thread on Polycount
- [UDK Lightmap Resolutions](http://boards.polycount.net/showthread.php?t=71033) thread on Polycount
- [Texture Atlas Generator](http://www.scriptspot.com/3ds-max/scripts/texture-atlas-generator)
- [RadiosityNormalMap](https://wiki.polycount.com/wiki/RadiosityNormalMap)

## Software

- [RGBM Encoder - Polycount Forum](http://www.polycount.com/forum/showthread.php?t=121383)
- [Beast](http://gameware.autodesk.com/beast) is used in [Unreal Engine 3](http://www.unrealengine.com/) and [Unity3D](http://unity3d.com/support/documentation/Manual/LightmappingInDepth.html)
- [giles](http://www.frecle.net/index.php?show=giles.about)
- [Light Map Maker](http://download.cnet.com/Light-Map-Maker/3000-6677_4-10173636.html) (freeware)

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing) [Category:TextureTypes](https://wiki.polycount.com/wiki/Category%3ATextureTypes) [Category:Light map](https://wiki.polycount.com/wiki/Category%3ALight_map) [Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary) [Category:EnvironmentLighting](https://wiki.polycount.com/wiki/Category%3AEnvironmentLighting)
