---
source: https://wiki.polycount.com/wiki/Specular_color_map
revision: 4899
revision_date: 2014-08-14T17:30:27Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Specular_color_map?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Specular color map

# Specular Color Map

A texture that controls the intensity/color of the specular highlights from real-time lights.

Usually a specular map simply controls the brightness of the highlights, at a per-pixel level. If the shader supports RGB the specular map can be used to colorize specular highlights, useful for surfaces that have more complex reflective properties like metals, beetle shells, etc.

Sometimes a shader will also support per-pixel control for the width or power of the specular highlights, this is often called the [Specular gloss map](https://wiki.polycount.com/wiki/Specular_gloss_map).

## Specular Tutorials

- [Gamma Corrected Specularity](http://www.polycount.com/forum/showthread.php?t=84697) on the Polycount forum.
- [Brief Considerations About Materials](http://www.manufato.com/?p=902) by [Pedro Toledo](http://www.manufato.com/?page_id=2) is a great explanation of how specular works in computer graphics, including why people use inverse-hue specular color maps. In the [Polycount thread about this article](http://www.polycount.com/forum/showthread.php?p=1226770#post1226770), [Jordan 'JordanW' Walker](http://mutantspoon.com/) explains how gamma affects specular color as well.
- [specular maps and normal maps](http://www.polycount.com/forum/showthread.php?t=40055) archive thread from Polycount has tons of tips and information about specular maps.
- [Creating Models in Quake 4](http://www.iddevnet.com/quake4/ArtReference_CreatingModels#head-4152af2ebdcdf51e21eaf84fd7ea3f511a7a1fab) by [Raven Software](http://www.ravensoft.com/) has a great section on creating specular maps for Quake 4 characters.
- [Hard Surface Texture Painting](http://forums.cgsociety.org/showthread.php?f=46&t=373024) by [Stefan Morrell](http://stefan-morrell.cgsociety.org/gallery/) has some information on painting a specular map for metal surfaces.
- [Texturing Tutorial](http://www.nextgenhardsurface.com/index.php?pageid=racer445) by [Evan 'racer445' Herbert](http://racer445.com/) has some tips about creating specular maps.
- [Why so blue?](http://www.polycount.com/forum/showthread.php?t=64286) thread on the Polycount forum has an informed discussion about why the color blue is used for human skin specular maps.

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing) [Category:TextureTypes](https://wiki.polycount.com/wiki/Category%3ATextureTypes) [Category:Specular map](https://wiki.polycount.com/wiki/Category%3ASpecular_map)
