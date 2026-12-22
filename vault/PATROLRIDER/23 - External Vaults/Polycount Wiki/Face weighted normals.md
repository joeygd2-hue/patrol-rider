---
source: https://wiki.polycount.com/wiki/Face_weighted_normals
revision: 9030
revision_date: 2026-04-25T14:36:39Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Face_weighted_normals?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Face weighted normals

Face weighted normals (FWN) is a technique to improve shading for 3d models. Shading can be improved by adding bevels and altering the [vertex normals](VertexNormal.md) to be perpendicular on the larger flat polygons. This forces the shading to be blended across the smaller bevel faces, rather than across the entire model.

However, the added bevels will often create long thin triangles, which can significantly reduce rendering performance. See [Counting Quads](http://blog.selfshadow.com/2012/11/12/counting-quads/).

- [SunglassesKhronos glTF asset](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/SunglassesKhronos#modeling-with-face-weighted-normals) includes a mini-tutorial on face-weighted normals
- 3ds Max has a tool named the [Weighted Normals Modifier](https://help.autodesk.com/view/3DSMAX/2026/ENU/?guid=GUID-6BFC22D5-D9DA-45BC-87A7-D95BFAD083E1)
- Blender has a tool named the [Weighted Normal Modifier](https://docs.blender.org/manual/en/latest/modeling/modifiers/normals/weighted_normal.html)
- [I'm an tech artist in the industry and I'd love to clear up some misconceptions about rendering and game art workflows that I frequently see in comments from SC fans](https://www.reddit.com/r/starcitizen/comments/3ogi3o/im_an_tech_artist_in_the_industry_and_id_love_to/)
- [Decal technique from Star Citizen](http://polycount.com/discussion/155894/decal-technique-from-star-citizen/p1) Polycount Forum thread
- [A short explanation about custom vertex normals (tutorial)](http://polycount.com/discussion/154664/a-short-explanation-about-custom-vertex-normals-tutorial/p1) Polycount Forum thread
- [Face weighted normals](http://polycount.com/discussion/85809/face-weighted-normals/p1) Polycount Forum thread
- [Weighted Vertex Normals](http://www.bytehazard.com/articles/vertnorm.html)
- [FrostSoft: SHADING INTERPOLATION (VNT documentation/ Superspecular soft edges)](https://web.archive.org/web/20160128060607/http://frostsoft.blogspot.com/2012/01/shading-interpolation-vertex-normals.html)
- [Superspecular soft edges tutorial chapter 1](http://polycount.com/discussion/66139/superspecular-soft-edges-tutorial-chapter-1/p1) Polycount Forum thread

<figure>
<img src="images/Bevels_normals.jpg" title="Bevels can be added, and vertex normals can be adjusted for clean shading. From the readme for the SunglassesKhronos glTF sample asset, by Eric Chadwick" width="900" />
<figcaption>Bevels can be added, and vertex normals can be adjusted for clean shading.<br />
From the readme for the <a href="https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/SunglassesKhronos#modeling-with-face-weighted-normals">SunglassesKhronos glTF sample asset</a>, by <a href="https://ericchadwick.com/">Eric Chadwick</a></figcaption>
</figure>

<figure>
<img src="images/Oliverio_bevel_normals.gif" title="Bending normals on bevelled models. From the tutorial Shading techniques Superspecular soft edges, by Paolo Oliverio" />
<figcaption>Bending normals on bevelled models.<br />
From the tutorial <a href="https://web.archive.org/web/20091118172412/http://deadlineproof.com:80/model-shading-techniques-soft-edge-superspecular/">Shading techniques Superspecular soft edges</a>, by <a href="http://deadlineproof.com/">Paolo Oliverio</a></figcaption>
</figure>

## FWN Tools

- 3ds Max: [wnormals](https://github.com/pmnuckels/wnormals) by Martijn Buijs
- Blender: [Normal Editor](https://www.blend4web.com/en/article/131/) by Blend4Web
- Maya: [mig Normal Tools](http://wiki.polycount.com/wiki/VertexNormal#mig_Normal_Tools) by Mika Göös

## More Information

- [Normal map](Normal%20map.md)
- [Smoothing Groups](Smoothing%20Groups.md)
- [Vertex color](Vertex%20color.md)
- [VertexNormal](VertexNormal.md)

------------------------------------------------------------------------

[Category:CharacterModeling](https://wiki.polycount.com/wiki/Category%3ACharacterModeling) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique)
