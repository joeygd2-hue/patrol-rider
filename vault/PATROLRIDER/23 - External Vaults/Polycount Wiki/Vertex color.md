---
source: https://wiki.polycount.com/wiki/Vertex_color
revision: 8408
revision_date: 2016-12-08T01:41:11Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Vertex_color?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Vertex color

Each vertex in a mesh can optionally store a RGB color value, and/or a vertex alpha value. This can be used for a variety of interesting effects and [shader](https://wiki.polycount.com/wiki/Shaders) inputs.

Vertex color and vertex alpha can be used for [multitexturing](https://wiki.polycount.com/wiki/MultiTexture), [transparency](https://wiki.polycount.com/wiki/Transparency_map), [ambient occlusion](Ambient%20occlusion%20map.md), etc.

## Usage

Vertex color is typically multiplied against the Diffuse Color, colorizing/darkening the color map.

Vertex color can also be used for controlling blends between different texture sets, controlling [transparency](https://wiki.polycount.com/wiki/Transparency_map), providing per-vertex sound effects in response to collisions, controlling which [foliage](Foliage%20Vertex%20Color.md) vertices are affected by a "wind" vertex shader, etc.

When used for non-color effects, typically each color channel is treated as a separate monochrome set of values, so for example RGB vertex color can control three different per-vertex effects. Vertex alpha works this way, it is a single channel of vertex color data.

[image: Vertex color can be used to add volume to unlit [Foliage](https://wiki.polycount.com/wiki/File:Foliage) geometry. Image by [Eric Chadwick](http://ericchadwick.com).](VertexColor_Tree.gif "Vertex color can be used to add volume to unlit Foliage geometry. Image by Eric Chadwick.")  

## Multiple Colors per Vertex

A single vertex can be assigned multiple vertex colors, depending on the game engine and mesh format.

This duplicates the vertex when it is loaded into the game, once for each color, slightly increasing the memory cost.

When vertices along an edge contain two different vertex colors, the color may change suddenly from one triangle to the next, creating a hard color edge instead of the typical blending normally seen across vertices. This is typically done by applying color to a face selection rather than vertices.

In Maya, Vertex Faces allows for applying color in a vertex/face hybrid mode. 3ds Max has this method this as well.

## Tools

- [Advanced Vertex Painter](http://www.synoptic-entertainment.com/downloads/item/56-unity3d-advanced-vertex-painter) for Unity
- [VPaint](http://forum.unity3d.com/threads/vpaint-advanced-vertex-painting-released.192711/) (\$) for Unity
- [Asset Store search "vertex paint"](https://www.assetstore.unity3d.com/en/#!/search/vertex%20paint) for Unity
- [Painting Per Channel Vertex Color in XSI](http://polycount.com/discussion/180619/painting-per-channel-vertex-color-in-xsi) Polycount Forum thread

## Tutorials

- [Vertex painting for UDK @ Eat3d](http://eat3d.com/free/vertex_painting)
- [Foliage Vertex Color](Foliage%20Vertex%20Color.md)
- [Ambient occlusion vertex color](https://wiki.polycount.com/wiki/Ambient_occlusion_vertex_color)
- [Removing Vertex Colors](https://wiki.polycount.com/wiki/Removing_Vertex_Colors)
- [Vertex Color Tutorial for 3ds Max](http://www.polycount.com/forum/showthread.php?t=41232&page=274)
- [Vertex Color Use in Maya Questions](http://www.polycount.com/forum/showthread.php?t=80166)

------------------------------------------------------------------------

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique) [Category:TextureTypes](https://wiki.polycount.com/wiki/Category%3ATextureTypes)
