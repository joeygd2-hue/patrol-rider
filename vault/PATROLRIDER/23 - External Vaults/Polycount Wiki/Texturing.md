---
source: https://wiki.polycount.com/wiki/Texturing
revision: 8229
revision_date: 2016-05-12T12:59:51Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Texturing?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Texturing

Texturing refers to the act of producing 2d images for use with 3d models. Commonly referred to as "maps" or "skins".

Textures work in conjunction with [Shaders](https://wiki.polycount.com/wiki/Shaders) and [Materials](Material.md) to produce the final rendering. The game model needs [Texture Coordinates](Texture%20Coordinates.md) to wrap the texture onto the model. Multiple [Texture Types](Texture%20types.md) are often used to control different parts of the shader, such as [Normal map](Normal%20map.md) or [Specular color map](Specular%20color%20map.md).

A variety of techniques and [Tools](https://wiki.polycount.com/wiki/Tools) are used to make textures: painting by hand in a traditional 2d package, photo-manipulation, 3d scanning with a photogrammetry tool, painting in 3d directly on models, creating procedurally in a node-based material editor, [baking](Texture%20Baking.md) image data from one model to another, etc.

Artists need to make choices about the formatting of their textures, usually during the planning stage before creating the model/texture.

## Texture Types

[Texture types](Texture%20types.md) lists the different types of maps used for different effects, which depend on the game engine and visual style.

Images are made up of [Pixels](https://wiki.polycount.com/wiki/Pixel) and are split up into Red, Green and Blue components, also known as channels, and may additionally have an Alpha channel which can be used to store [opacity](https://wiki.polycount.com/wiki/Transparency_map) or another type of map or mask. Masks are images or layers used to control "How much of What", such as [Specular color maps](Specular%20color%20map.md) or [Specular gloss maps](https://wiki.polycount.com/wiki/Specular_gloss_map), and are typically (but not always) greyscale (pixels only utilizing one channel).

[Vertex color](Vertex%20color.md) is optionally used to control additional effects, such as blending between two images in the same model.

For the average prop, arrangements of map types might use Diffuse/Specular/Normal for a current-gen game. [Physical Based Rendering](PBR.md) setup might be Albedo/Microsurface/Reflectivity/Normal for a next-gen shader.

Other surfaces need more specialized shaders and textures, such as Skin or water.

## Texture Size

The dimensions of the image, how the model is [unwrapped](Texture%20Coordinates.md), the scale of the model and scene scale all equate to the resolution of the textured model when seen in-game. It is important that all objects in the scene have similar texture scaling to keep the overall look consistent; a low-resolution image looks jarring when placed next to a high-resolution one. Texture size is the first place to start for this decision, determining [texel](https://wiki.polycount.com/wiki/Texel), the ratio between UV space/Texture resolution/Scene and object scale when uv unwrapping the model is the second.

Images store pixels in two dimensions, and can be square or rectangular. Most engines require dimensions to be in powers of two: 2,4,8,16,3164,128,256,512,1024,2048,4096. Other engines may not require it, but an off-sized image can potentially harm performance.

- [How often are 4096 textures used in next-gen gaming](http://www.polycount.com/forum/showthread.php?t=134911) on the Polycount Forum

## Texture Channels

Channels are the color components in the image. Red, Green and Blue (RGB) are each stored as data in separate indices and some software can display each as a greyscale image. An additional channel named Alpha can also be present, but not always rendered into the composite.

Some formats store other channel types, such as HSL (Hue, Saturation, Luminance), CYMK (Cyan, Yellow, Magenta, Chroma/Black), or simply luminance or alpha.

[ChannelPacking](https://wiki.polycount.com/wiki/ChannelPacking) can be used to store different grayscale images in each of a texture's channels, which can save texture [Memory](https://wiki.polycount.com/wiki/Memory) but probably increases [draw calls](https://wiki.polycount.com/wiki/GameRenderingTerminology).

## Bit Depth

[Bit depth](https://wiki.polycount.com/wiki/BitDepth) is how much data is allotted to each pixel either in memory or in the file. More bits per pixel (bpp) increases the number of colors available for each channel. The 1 bit type has two colors, black and white (or off and on), and is often used for [transparent](https://wiki.polycount.com/wiki/Transparency_map) alpha testing - a simple sorting for whether or not a pixel is visible. 8 bits gives 256 colors per channel (16.7 million RGB colors), and is often the default mode for most applications. However, higher bpp means increased file size and memory use. It's not uncommon for a format to store colors unequally: 5 bits red, 6 bits green, 5 bits blue, for an example of a total 16 bit storage. Compression is another method to decrease the file size.

## Texture Compression

Textures often need to be [compressed](Texture%20Compression.md) to use in a game. Compression has three main benefits: reduce the file size in storage (on the hard drive), make for smaller downloads (important for mobile and web games), and improve texture memory (always a limited resource in games).

- [Texture formats](Texture%20formats.md) lists compressed and uncompressed game texture formats.
- [DXT](https://wiki.polycount.com/wiki/DXT) is a commonly-used compression format for games.

## Texture Tiling

Textures can be repeated across a model, by [Tiling](Tiling.md) the [TextureCoordinates](https://wiki.polycount.com/wiki/TextureCoordinates).

Rectangular textures packed inside a [Texture atlas](Texture%20atlas.md) can also be tiled.

## Texture Photography

- [ShoeBox: Mask Image](http://renderhjs.net/shoebox/) - by *[Hendrik-Jan "renderhjs" Schoenmaker](http://renderhjs.net)*
- [Taking Better Photos for Textures](http://udn.epicgames.com/Three/TakingBetterPhotosForTextures.html) - by *[Jordan Walker](http://www.mutantspoon.com/)*
- [Better Sharpening in Photoshop](http://boards.polycount.net/showthread.php?t=65262) - by *[Ben "poopinmymouth" Mathis](http://poopinmymouth.com)*
- [Texture Photography & Processing Tutorials](http://cgtextures.com/content.php?action=tutorials)

## More Information

- [:Category:Concept](https://wiki.polycount.com/wiki/%3ACategory%3AConcept)
- [CharacterSculpting](https://wiki.polycount.com/wiki/CharacterSculpting)
- [EnvironmentSculpting](EnvironmentSculpting.md)
- [MultiTexture](https://wiki.polycount.com/wiki/MultiTexture)
- [Shaders](https://wiki.polycount.com/wiki/Shaders)
- [Texture atlas](Texture%20atlas.md)
- [TextureCoordinates](https://wiki.polycount.com/wiki/TextureCoordinates)
- [TexturingTutorials](https://wiki.polycount.com/wiki/TexturingTutorials)

------------------------------------------------------------------------

[Category:Discipline](https://wiki.polycount.com/wiki/Category%3ADiscipline) [Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing)
