---
source: https://wiki.polycount.com/wiki/Overdraw
revision: 6050
revision_date: 2015-03-17T21:42:00Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Overdraw?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Overdraw

Overdraw means a screen pixel is being drawn more than once.

Overdraw can increase the [fill rate](https://wiki.polycount.com/wiki/FillRate) which can slow down the [frame rate](https://wiki.polycount.com/wiki/FrameRate). Re-rendering each pixel more than once is usually a waste of processing time. Overdraw should be avoided whenever possible.

Overdraw is usually caused by multiple triangles being drawn over each other, for example with particle effects or tree foliage. It is required if triangles are partially [transparent](https://wiki.polycount.com/wiki/Transparency_map), because the surfaces must be mixed together to create the final screen pixel.

------------------------------------------------------------------------

[Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary) [Category:Rendering](https://wiki.polycount.com/wiki/Category%3ARendering)
