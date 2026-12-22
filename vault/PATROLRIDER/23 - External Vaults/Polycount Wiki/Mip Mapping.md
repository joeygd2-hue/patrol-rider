---
source: https://wiki.polycount.com/wiki/Mip_Mapping
revision: 8400
revision_date: 2016-11-17T13:31:04Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Mip_Mapping?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Mip Mapping

## What is a Mip Map?

To render a texture more smoothly in a game, it is resized multiple times to make "mips," which are smaller versions of the texture. These smaller versions are swapped or blended with the original texture as the texture recedes in the scene.

Without mips, as unfiltered texture pixels get smaller than screen pixels they shimmer like crazy, because the pixels are quickly switching from one color to another. This is called "nearest neighbor" filtering. Instead games usually use bilinear, trilinear, or anisotropic filtering, for smoother texture rendering.

The term *mip* is based on the Latin phrase *multum in parvo*, meaning "much in a small space". See the [Wikipedia Mipmap page](http://en.wikipedia.org/wiki/Mipmap).

[image: Mip maps. Image by [NVIDIA](https://wiki.polycount.com/wiki/File:http%3A//developer.nvidia.com/).](nvidia_mipmaps.jpg "Mip maps. Image by NVIDIA.")  
Most game engines will create the mips automatically, if mips don't already exist in the texture file when it's loaded. If you create the mips yourself, you can do some interesting texture tricks, by taking advantage of the fact that the textures are swapped by distance... fogging, sharpening, fading out, etc.

[NVIDIA](http://developer.nvidia.com/object/General_FAQ.html#t1) says: *"Whether you're using mipmapping or not, you should never use "nearest" filtering, which causes texture swimming artifacts when textures are minified. Using mipmaps allows you to create accurately minified versions of your textures, so that they look as good as possible in the distance. Mipmapped textures only require 33% more memory than their non-mipmapped counterparts, so it is wise to trade off the small amount of extra memory for the vastly improved image quality. In addition, today's GPUs are optimized to handle mipmaps very efficiently, so the performance impact of using mipmaps is minimal."*

- NVIDIA whitepaper [image: Let's Get Small: Understanding MIP Mapping](https://wiki.polycount.com/wiki/File:Lets_Get_Small-2005.pdf) by Kevin Bjorke (4MB PDF). Helpful tips on using mips.
- [Making good mipmaps?](http://www.polycount.com/forum/showthread.php?t=92218) Polycount Forum Thread with tips.

## Mip Fading

Because of the way texture filtering works, distant polygons (and oblique polygons) usually use the smaller mip levels of a texture. This can be exploited for special effects, by purposefully editing the mip levels.

In the following example the original texture has been darkened, then the mips have been tinted with progressively brighter colors as they get smaller, using the [Nvidia DDS plugin](https://wiki.polycount.com/wiki/). This causes a velvet-like effect for the grass surface.

<table>
<tbody>
<tr class="odd">
<td rowspan="2"><figure>
<img src="images/Mip_mountblade-mip-fade-tutorial.jpg" title="mip_mountblade-mip-fade-tutorial.jpg" width="200" />
<figcaption>mip_mountblade-mip-fade-tutorial.jpg</figcaption>
</figure></td>
<td><figure>
<img src="images/Mip_mountblade-no-mip-fade_thumb.jpg" title="Without mip fading." width="400" />
<figcaption>Without mip fading.</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><figure>
<img src="images/Mip_mountblade-yes-mip-fade_thumb.jpg" title="Mip fading has been added." width="400" />
<figcaption>Mip fading has been added.</figcaption>
</figure></td>
</tr>
<tr class="odd">
<td colspan="2"><p>Mip map fading tutorial and examples. Images by <a href="http://wypierpapier.blogspot.com/">'Gutekfiutek'</a>.</p></td>
</tr>
</tbody>
</table>

## Testing the Mip Level

Use an image with custom mip levels to test which texture size the assets use the most. It's easy then to see which assets are never using the higher mips, and can thus use smaller textures.

<img src="images/Mip_colors_chadwick.jpg" title="A mip map test file applied to all objects in a scene, shows the optimal texture sizes. Image by Eric Chadwick." width="400" alt="A mip map test file applied to all objects in a scene, shows the optimal texture sizes. Image by Eric Chadwick." />  
![](https://wiki.polycount.com/wiki/File:Mip_colors_2014_chadwick.zip) Mip map test file in [DDS](https://wiki.polycount.com/wiki/DDS) format.

See also [Optimal texture size?](http://www.polycount.com/forum/showthread.php?t=60842) on the Polycount Forum.

- [<http://aras-p.info/blog/2011/05/03/a-way-to-visualize-mip-levels/>](http://aras-p.info/blog/2011/05/03/a-way-to-visualize-mip-levels/)
- [<https://docs.unrealengine.com/udk/Three/ViewModes.html#Texture> Density](https://docs.unrealengine.com/udk/Three/ViewModes.html#Texture%20Density)
- [<https://docs.unrealengine.com/latest/INT/Engine/UI/LevelEditor/Viewports/ViewModes/#lightmapdensity>](https://docs.unrealengine.com/latest/INT/Engine/UI/LevelEditor/Viewports/ViewModes/#lightmapdensity)
- [<http://docs.cryengine.com/display/SDKDOC2/Texels+Per+Meter>](http://docs.cryengine.com/display/SDKDOC2/Texels+Per+Meter)

## Nvidia DDS Plugin for Photoshop

If you're using the [DDS](https://wiki.polycount.com/wiki/DDS) the [NVIDIA DDS plugin for Photoshop](http://developer.nvidia.com/nvidia-texture-tools-adobe-photoshop) the [NVIDIA DDS plugin for Photoshop](http://developer.nvidia.com/nvidia-texture-tools-adobe-photoshop) has a great interface for testing mips settings and creating custom mips. However it doesn't work in a 64bit operating system.

### Sharpening Settings window

[image: The Sharpening Settings dialog. Image by [NVIDIA](https://wiki.polycount.com/wiki/File:http%3A//developer.nvidia.com/).](tmp.320.nvidiadds_sharpeningsettings.jpg "The Sharpening Settings dialog. Image by NVIDIA.")  
Each of the numbered boxes at the bottom corresponds to one of the mip levels... "Image" is the top mip level, and they descend from there.

The number of boxes you need to adjust depends on how large your original image is. For example a 256x256 map only has nine mip levels: 256,128,64,32,16,8,4,2, and 1 (1x1). So you would only have to adjust the boxes from Image to 8.

It takes some testing to see what works best. Something that helps is the 3D Preview button, just make sure to adjust the Preview Settings first so it doesn't have to make a ton of different compressions each time you change a setting.

------------------------------------------------------------------------

[Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique) [Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary)
