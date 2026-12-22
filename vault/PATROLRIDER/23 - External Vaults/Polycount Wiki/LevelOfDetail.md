---
source: https://wiki.polycount.com/wiki/LevelOfDetail
revision: 8941
revision_date: 2023-07-16T15:24:52Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/LevelOfDetail?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# LevelOfDetail

A **L**evel **o**f **D**etail model ([LOD](https://wiki.polycount.com/wiki/LOD)) is a lower-resolution version of a game model. The lower-res version is used to improve performance by being swapped in whenever the higher-resolution of the game model is not apparent anymore, for example when it is a certain distance from the player. Usually LODs have a lower vertex count (50% or so) and simpler [shader](https://wiki.polycount.com/wiki/%3ACategory%3AShaders) (diffuse only, for example).

## LOD Levels

LOD0 is the highest level of detail, your original model. Zero is always the highest because the number of LODs is unknown, so if you need more LODs you can just increment the number.

<table>
<tbody>
<tr class="odd">
<td><p><em>I've built / supervised the building of thousands of AAA assets with multiple (up to 7) manual LODs and am confident in saying that the quality and efficiency of your LODs is determined almost entirely by the UV layout.<br />
<br />
I generally give this advice to new starters etc..<br />
<br />
Build a low LOD, UV it and follow that layout for the high one. ( You can shove the bits that aren't in the low off to one side)<br />
<br />
This makes manual Lodding easy because you can simply tear geometry out without breaking UVs and also means autolodders can do a better job as they're not hamstrung by disparate UV layouts.<br />
<br />
It also means your low LODs look good so you can bring them in earlier and make the game go fasterer.</em><br />
<br />
- -<a href="https://polycount.com/discussion/comment/2684527/#Comment_2684527">poopipe</a></p></td>
</tr>
</tbody>
</table>

LOD1 is sometimes done by hand, especially for rigged organics (creatures, people, etc.). A lot of game developers automate LOD2, LOD3, LOD4, etc. with automatic [Decimation](https://wiki.polycount.com/wiki/Decimation) tools.

LODs can have different UVs. There's reasons both for and against keeping the same UVs. If you keep the same UVs, that means you can use the same texture for whatever LODs use the same UVs. However, this also means you're now likely holding a higher res texture in memory for models that probably don't need that higher resolution texture. That rabbit hole gets deeper, but the short answer is: They can use the same UVs, or they can use different UVs. There is no hard and fast rule.

If you are using the same texture/uv layout for the LODs, won't the texture decrease in resolution as it goes down the LOD chain? In short: It's complicated, and in many cases you're still paying the cost for the highest resolution of the texture. A quick-and-dirty way of reducing a significant amount of that cost is to do a mip-split, where you actually split the top mip level from the rest.

## LOD Metrics

There are many methods for determining when to swap; the most common is based on distance. Another method is to swap depending on how fast the player is moving, because a player typically won't notice the drop in quality for a fast-moving object. Yet another method is to drop to lower LODs when the framerate drops below a certain number.

## Automatic LOD

When using automatic LOD generation there are different approaches how a algorithm handles it

- Vertex Removal: new triangles are formed
- Triangle Removal: a triangle is removed
- Edge Removal:a edge is collapsed into a point
- Triangle Collapse: a triangle is collapsed to a point

These method are the reason why sometimes a mesh doesn't look it should. Because a algorithm can't determine what you need to keep and what not While the terms are here used in the automatic lod generation the same concepts can be applied to hand-made LOD's

## Links

- [Questioning my LOD workflow](http://polycount.com/discussion/198436/questioning-my-lod-workflow) on the Polycount Forum
- [Polygon Count](https://wiki.polycount.com/wiki/PolygonCount) on the Polycount Wiki
- [LOD resources/information anyone?](http://www.polycount.com/forum/showthread.php?t=74619) on the Polycount Forum
- [LoDs: From how many tris does it make sense?](http://www.polycount.com/forum/showthread.php?t=89241) on the Polycount Forum

------------------------------------------------------------------------

[Category:CharacterModeling](https://wiki.polycount.com/wiki/Category%3ACharacterModeling) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary)
