---
source: https://wiki.polycount.com/wiki/Material_IDs
revision: 6082
revision_date: 2015-03-20T00:54:40Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Material_IDs?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Material IDs

Material IDs are used to split a model's surface into multiple [Materials](Material.md).

Normally a model can only use a single material. However a number can be assigned to sets of [Polygons](https://wiki.polycount.com/wiki/Polygon) which each correspond to a particular material.

When the surface is split to use different materials, this does not create a visible split on the model. However a [game engine](https://wiki.polycount.com/wiki/%3ACategory%3AGameEngines) must duplicate the [vertices](https://wiki.polycount.com/wiki/Vertex) along the seam, which increases the vertex count of the model in-game. These are called "material splits" (see [Whitepapers](https://wiki.polycount.com/wiki/Whitepapers)).

------------------------------------------------------------------------

[Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary) [Category:Rendering](https://wiki.polycount.com/wiki/Category%3ARendering)
