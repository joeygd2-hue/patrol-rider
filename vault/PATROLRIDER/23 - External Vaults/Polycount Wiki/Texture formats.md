---
source: https://wiki.polycount.com/wiki/Texture_formats
revision: 8558
revision_date: 2017-09-25T12:43:33Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Texture_formats?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Texture formats

In game development, artists may have several sets of texture files:

1.  Source files, native to an image editor such as Photoshop's PSD, stores all editing information such as layers, and high [BitDepths](https://wiki.polycount.com/wiki/BitDepth).
2.  Preview files, for previewing on 3D models or importing into a level editor, does not store layers, usually only [8 bit](https://wiki.polycount.com/wiki/BitDepth).
3.  Runtime files, flattened and [compressed](Texture%20Compression.md) files used directly by a game engine, often lossy so not good for editing.

## Source Formats

Source texture formats are used be artists because these make it easier to edit the textures. These formats do not lose any quality when saved multiple times (lossless compression or none at all), they save all the layers and channels (makes editing easier), and they support higher bit depths (more colors means higher quality and easier editing).

- [EXR](https://wiki.polycount.com/wiki/EXR)
- [PSD](https://wiki.polycount.com/wiki/PSD)
- [TIF](https://wiki.polycount.com/wiki/TIF)

## Preview Formats

Preview textures are only needed because most 3d tools do not properly support "source" texture formats. Preview files are usually not edited directly, they are always saved from source files. We have several [Photoshop tools for exporting](https://wiki.polycount.com/wiki/PhotoshopTools) preview files quickly. Some of these are [Lossy](https://wiki.polycount.com/wiki/Lossy) formats, meaning they add noise or other artifacts when saved.

- [BMP](https://wiki.polycount.com/wiki/BMP)
- [GIF](https://wiki.polycount.com/wiki/GIF) (lossy, only 256 colors)
- [JPG](https://wiki.polycount.com/wiki/JPG) (lossy)
- [PNG](https://wiki.polycount.com/wiki/PNG)
- [TGA](https://wiki.polycount.com/wiki/TGA)
- [TIF](https://wiki.polycount.com/wiki/TIF)

## Runtime Formats

Runtime texture formats are used directly by the game engine.

Most of these are compressed to conserve memory and bandwidth, which means they lose some image quality. It is rarely recommended to edit runtime textures; source files should be used instead.

- [3Dc](https://wiki.polycount.com/wiki/3Dc)
- [DDS](https://wiki.polycount.com/wiki/DDS) Direct Draw Surface format, which can contain uncompressed, paletted, and compressed variants.
- [DXT](https://wiki.polycount.com/wiki/DXT) DirectX Texture format.
- [PVR](https://wiki.polycount.com/wiki/PVR)
- [S3TC](https://wiki.polycount.com/wiki/S3TC)
- [TPL](https://wiki.polycount.com/wiki/TPL)
- [VTF](https://wiki.polycount.com/wiki/VTF) Valve Texture Format, used in Source Engine games.

Certain specific compression formats are supported in hardware, which means they stay compressed as they are sent to the video card, which speeds up memory bandwidth and can save a significant amount of space in memory.

Runtime formats also commonly have pre-created [mip levels](https://wiki.polycount.com/wiki/Mipmap) stored in them, so the game engine doesn't have to create the mips on load, which helps to reduce the time it takes to load the game level.

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing)
