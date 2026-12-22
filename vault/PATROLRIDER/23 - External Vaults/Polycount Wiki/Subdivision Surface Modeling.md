---
source: https://wiki.polycount.com/wiki/Subdivision_Surface_Modeling
revision: 9037
revision_date: 2026-08-14T15:58:01Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Subdivision_Surface_Modeling?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Subdivision Surface Modeling

This is a modeling technique for making high-resolution models, by manipulating a lower-resolution "cage" model and using software to subdivide for a smoother surface.

Subdividing increases the number of vertices on the model, making curves more rounded. Usually each subdivision level increases the vertex count 4x the original count.

For game artists, "high-poly hard-surface" usually means creating mechanical/constructed models, which are used to bake into [Normal Maps](https://wiki.polycount.com/wiki/Normal_Maps) and other [types of textures](https://wiki.polycount.com/wiki/%3ACategory%3ATextureTypes), which are in turn used on lower-resolution game-friendly models.

Subdivision surfaces can also be used for organic shapes.

Not to be confused with [SmoothingGroups](https://wiki.polycount.com/wiki/SmoothingGroups). Sometimes the term "box modeling" is used, though this applies only to the cage modeling process, not to the subdivision.

## Subdivision Methods

There are many ways to subdivide models. 3ds Max uses mostly the Meshsmooth or Turbosmooth modifiers, while Maya uses mostly the Smooth Mesh Preview (3 key) or Subdiv Proxy.

Beware: Maya's "Subdivision Surface" system is a specialized case which allows different subdivision levels in different areas; this is different from most other modeling tools which divide the whole model instead.

Many tools now support Pixar's [OpenSubdiv library](http://graphics.pixar.com/opensubdiv) which may help solve this issue. However the full modeling pipeline should be tested early, to avoid costly errors later on.

### Creases

Some 3d modeling tools support edge creasing, which allows setting subdivision tension on specific edges. This creates degrees of edge "hardness".

These crease weights typically only work within the original modeling software and are not exportable.

Models made for games are often exported to work with multiple modeling and baking tools... trying to export a model with creases or local subdivisions may not retain the original modeler's intent.

## Primers

![](images/Subd_frankpolygon.png) [Sketchbook: Frank Polygon](https://polycount.com/discussion/221392/sketchbook-frank-polygon/p1) Polycount thread by [FrankPolygon](https://polycount.com/profile/FrankPolygon)

![](images/Subd_howthefuck.png) [How The F\*#% Do I Model This?](https://polycount.com/discussion/56014/how-the-f-do-i-model-this-reply-for-help-with-specific-shapes-post-attempt-before-asking/p1) Polycount forum thread.

![](images/Subd_subdsurfacesoverview.png) [Subdivision Surfaces: Overview](http://www.youtube.com/watch?v=ckOTl2GcS-E) video from [The GuerrillaCG Project](http://www.guerrillacg.org/about)

![](images/Subd_subdtopologyartifacts.png) [Subdivision Topology Artifacts](http://www.youtube.com/watch?v=k_S1INdEmdI) video from [The GuerrillaCG Project](http://www.guerrillacg.org/about)

![](images/Subd_opensubdiv.png) [OpenSubdiv - Modeling Tips](http://graphics.pixar.com/opensubdiv/docs/mod_notes.html) by [Pixar](http://graphics.pixar.com/).

![](images/Subd_inorganicfundamentals1.png) [Hard Surface Fundamentals](http://vimeo.com/10941211) for 3ds Max by [Grant 'sathe' Warwick](http://digitalapprentice.net/)

![](images/Subd_tecnicasmodelado.png) [Técnicas modelado por subdivisión](http://web.archive.org/web/20170705234648/http://www.etereaestudios.com/training_img/subd_tips/index.htm) by [Cristóbal Vila](http://www.etereaestudios.com/)

![](images/Subd_subdmodelingprimer.png) [subdivisionmodeling.com: The POLE](http://probiner.x10.mx/forum/showthread.php?tid=4) from the defunct subdivisionmodeling.com

![](images/Subd_gotwires.png) [gotwires](http://pushingpoints.com/v2/got-wires/) Got Wires is all about Subdivision Modeling: Video Tutorials, Sub-D Wires and Modeling Resources.

![](images/Subd_wikipedia.png) [Subdivision surface - Wikipedia](http://en.wikipedia.org/wiki/Subdivision_surface) has good technical info about sub-d.

![](images/Subd_perna.png) [Shared: My Technical Talk content](http://www.polycount.com/forum/showthread.php?t=134116) by [Per 'Perna' Abrahamsen](http://www.3pointstudios.com).

[How u model dem shapes? Image Ripped!](http://polycount.com/discussion/157205/how-u-model-dem-shapes-image-ripped) by [cookedpeanut](http://polycount.com/profile/cookedpeanut)

![](images/SubD_Makkon.jpg) [Pinterest: Hard Surface Topology](https://www.pinterest.com/Makkon06/hard-surface-topology/) by [Ben 'Makkon' Hale](http://polycount.com/discussion/comment/2466138/#Comment_2466138)

[Modeling workflows and their advantages\disadvantages on the workplace .](http://polycount.com/discussion/182056/modeling-workflows-and-their-advantages-disadvantages-on-the-workplace)

## Hard Surfaces

<img src="images/Subd_benbolton.jpg" title="subd_benbolton.jpg" width="120" alt="subd_benbolton.jpg" /> [Proboolean + Dynamesh hardsurface workflow tutorial](http://polycount.com/discussion/168610/proboolean-dynamesh-hardsurface-workflow-tutorial/p1)

<img src="images/Subd_SimonFuchs.jpg" title="subd_SimonFuchs.jpg" width="120" alt="subd_SimonFuchs.jpg" /> [Basic Hardsurface Tutorials By Simon Fuchs.](https://gumroad.com/simonfuchs)

![](images/Subd_howumodeldemshapes.png) [How The F\*#% Do I Model This? - Reply for help with specific shapes](http://polycount.com/discussion/56014/how-the-f-do-i-model-this-reply-for-help-with-specific-shapes/p1) thread on the Polycount Forum.

<img src="images/Subd_floatingpanelinglines.jpg" title="subd_floatingpanelinglines.jpg" width="120" alt="subd_floatingpanelinglines.jpg" /> [Making paneling lines as a floater for 3ds Max](http://wiki.polycount.com/wiki/File:Subd_floatingpanelinglines.jpg) by [Ralphie 'boyluya' Agenar](http://boyluya.blogspot.com/). From the Polycount Forum thread [Firefall - Hard surface Art Dump](http://www.polycount.com/forum/showthread.php?t=115361).  
![](images/Subd_probooleans.png) [Using ProBooleans in 3ds Max for sub-d modeling](http://www.polycount.com/forum/showthread.php?t=106272) Polycount forum thread.

![](images/Subd_per1283dtutorials.png) [3D Tutorials](http://www.per128.com/pages_tutorials/index.html) from [Per Abrahamsen aka Per128](http://www.per128.com/)

![](images/Subd_marcusaseth.png) [Minitutorials by Marcus Aseth](http://www.polycount.com/forum/showthread.php?t=86882) - by *[Marcus Aseth](http://www.polycount.com/forum/member.php?u=41030)*. Modeling gun parts, etc.

![](images/Subd_slipgatecentral.png) [hard surface modelling hints pt1](http://www.youtube.com/watch?&v=epqUf2SI3kw) - by *['slipgatecentral'](http://slipgateworks.blogspot.com/)*. Creating floaters in Maya, short video tutorial.

![](images/Subd_circularholes.png) [How to create circular holes by subdivision](http://www.etereaestudios.com/training_img/subd_tips/agujeros.htm) by [Etereae Studios](http://www.etereaestudios.com) ([translated into English](http://translate.google.com/translate?hl=en&sl=es&tl=en&u=http://www.etereaestudios.com/training_img/subd_tips/agujeros.htm) by Google)

![](images/Subd_blaizer.png) [Subdivision Tips – Hard Surface Modelling](http://blog.whiteblaizer.com/tutorials/) by [Alberto 'Blaizer' Lozano](http://blog.whiteblaizer.com/) ([translated into English](http://translate.google.com/translate?hl=en&sl=es&tl=en&u=http://blog.whiteblaizer.com/tutorials) by Google)

![](images/Subd_doublesmooth.png) [Double Smooth](http://www.polycount.com/forum/showthread.php?t=117488) - by [Ben 'poopinmymouth' Mathis](http://www.poopinmymouth.com)Video tutorial demonstrates the double-smooth technique for fast sub-d modeling.

![](images/Subd_firehydrant.png) [Model a Detailed High Poly Fire Hydrant in 3ds Max](http://cg.tutsplus.com/tutorials/3d-art/model-a-detailed-high-poly-fire-hydrant-in-3ds-max/) - by *[Ben Tate](http://www.bentateonline.com)*

![](images/Sculpt_philipkmetal.png) [Matte Metal Tutorial](http://www.philipk.net/tutorials/materials/metalmatte/metalmatte.html) - by [Philip 'Philipk' Klevestav](http://www.philipk.net)Modeling and texturing a sci-fi metal plate wall using 3ds Max and Photoshop. More modeling and texturing tutorials at <http://www.philipk.net/tutorials.html>.

![](images/Subd_modelingbathroomtiles.png) [ModelingBathroomTiles](https://wiki.polycount.com/wiki/ModelingBathroomTiles) - by [okkun](http://www.valent.us)

![](images/Subd_modelinghipolyweaponsispainful.png) [modeling hi poly weapons is painful, any tips?](http://polycount.com/discussion/37457/modeling-hi-poly-weapons-is-painful-any-tips) from the Polycount Forum.

![](images/Subd_technicalhighpolyworkflow.png) [Technical highpoly workflow tutorial and scripts](http://polycount.com/discussion/38222/technical-highpoly-workflow-tutorial-and-scripts) from the Polycount Forum.

![](images/Subd_chainmailneox.png) [Modeling chainmail in 3ds Max](http://polycount.com/discussion/comment/1115091/#Comment_1115091) - by *[Steffen "Neox" Unger](http://polyphobia.de)*

<span id="OS"></span>

## Organic Surfaces

![](images/Subd_makingofmoff.png) [The Making of Moff - High Polygon Realistic Character Creation](https://web.archive.org/web/20080714114321/http://www.daz-art.com/hi_poly_tut.htm) - by *[Darren "Daz" Pattenden](https://www.artstation.com/dazp)*

![](images/Subd_shoelaces.png) [Modeling shoe laces, boot laces... etc.](http://polycount.com/discussion/71189/modeling-shoe-laces-boot-laces-etc) from the [Polycount Boards](http://boards.polycount.net/)

![](images/Subd_digitalsculpturetechniques.png)[Digital Sculpture Techniques](http://www.theminters.com/misc/articles/derived-surfaces/index.htm) by [Bay Raitt](http://cube.phlatt.net/home/spiraloid/) and [Greg Minter](http://www.izware.com/)

![](images/Subd_thepole.png)[The Pole](http://web.archive.org/web/20101231124113/http://www.subdivisionmodeling.com/forums/showthread.php?t=907) from the [Subdivisionmodeling.com](http://www.subdivisionmodeling.com/) forum. Saved here: [Media:SubdivisionModelingDotCom_The-Pole.pdf](https://wiki.polycount.com/wiki/Media%3ASubdivisionModelingDotCom_The-Pole.pdf) (10MB PDF)

![](images/Subd_thepolerevised.png)[The Pole - Revised](http://web.archive.org/web/20110101013544/http://www.subdivisionmodeling.com/forums/showthread.php?t=8000) from the [Subdivisionmodeling.com](http://www.subdivisionmodeling.com/) forum

![](images/Subd_thebody.png)[Media:SubdivisionModelingDotCom_Topology-Body.pdf](https://wiki.polycount.com/wiki/Media%3ASubdivisionModelingDotCom_Topology-Body.pdf) (1MB PDF) from the [Subdivisionmodeling.com](http://www.subdivisionmodeling.com/) forum.

![](images/Subd_thehead.png)[Media:SubdivisionModelingDotCom_Topology-Head.pdf](https://wiki.polycount.com/wiki/Media%3ASubdivisionModelingDotCom_Topology-Head.pdf) (8MB PDF) from the [Subdivisionmodeling.com](http://www.subdivisionmodeling.com/) forum.

## Tips & Tricks

<img src="images/Subdiv_plasticchair.jpg" title="subdiv_plasticchair.jpg" width="512" alt="subdiv_plasticchair.jpg" /> <img src="images/Subdiv_roundinsets.jpg" title="subdiv_roundinsets.jpg" width="512" alt="subdiv_roundinsets.jpg" /> <img src="images/Subdiv_tubes-oblastradiuso.jpg" title="subdiv_tubes-oblastradiuso.jpg" width="512" alt="subdiv_tubes-oblastradiuso.jpg" /> <img src="images/Subdiv_transition.jpg" title="subdiv_transition.jpg" width="512" alt="subdiv_transition.jpg" /> <img src="images/Subdiv_cylinder-extrusion.jpg" title="subdiv_cylinder-extrusion.jpg" width="512" alt="subdiv_cylinder-extrusion.jpg" /> <img src="images/Subdiv_cylinder-extrusion3.png" title="subdiv_cylinder-extrusion3.png" width="512" alt="subdiv_cylinder-extrusion3.png" /> <img src="images/Subdiv_gunstock-racer445.jpg" title="subdiv_gunstock-racer445.jpg" width="512" alt="subdiv_gunstock-racer445.jpg" /> <img src="images/Subdiv_bolt-insets.png" title="subdiv_bolt-insets.png" width="512" alt="subdiv_bolt-insets.png" /> <img src="images/Santos_Polygone-Table-Stage-2.png" title="Santos_Polygone-Table-Stage-2.png" width="512" alt="Santos_Polygone-Table-Stage-2.png" /> <img src="images/Santos_PolygonTableSketchA.png" title="Santos_PolygonTableSketchA.png" width="512" alt="Santos_PolygonTableSketchA.png" /> <img src="images/Santos_Polygon-Table_v04.png" title="Santos_Polygon-Table_v04.png" width="512" alt="Santos_Polygon-Table_v04.png" /> <img src="images/Santos_MovingPolesv01_web.png" title="Santos_MovingPolesv01_web.png" width="512" alt="Santos_MovingPolesv01_web.png" /> <img src="images/Subdiv_stepdownguide.png" title="subdiv_stepdownguide.png" width="512" alt="subdiv_stepdownguide.png" /> <img src="images/Subdiv_quad_topology_tips_PeterSatera.jpg" title="subdiv_quad_topology_tips_PeterSatera.jpg" width="512" alt="subdiv_quad_topology_tips_PeterSatera.jpg" />

## More Information

- [How The F\*#% Do I Model This? - Reply for help with specific shapes - (Post attempt before asking)](http://www.polycount.com/forum/showthread.php?t=56014) Polycount forum thread.
- [Polyhertz's 3dsMax script - 'Quick High-Poly'](http://polycount.com/discussion/174639/polyhertzs-3dsmax-script-quick-high-poly)
- [select every other edge on collapsed subdivided mesh - 3dsmax](http://polycount.com/discussion/comment/1087295/#Comment_1087295) Polycount forum thread (how to reverse-engineer a subdivided mesh)
- [BaseMesh](https://wiki.polycount.com/wiki/BaseMesh)
- [CharacterSculpting](https://wiki.polycount.com/wiki/CharacterSculpting)
- [PolygonCount](https://wiki.polycount.com/wiki/PolygonCount)
- [ReTopologyModeling](ReTopologyModeling.md)
- [Tools](https://wiki.polycount.com/wiki/Tools)
- [Topology](Topology.md)

------------------------------------------------------------------------

[Category:Character](https://wiki.polycount.com/wiki/Category%3ACharacter) [Category:CharacterModeling](https://wiki.polycount.com/wiki/Category%3ACharacterModeling) [Category:Topology](https://wiki.polycount.com/wiki/Category%3ATopology) [Category:Environment](https://wiki.polycount.com/wiki/Category%3AEnvironment) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:PropsModeling](https://wiki.polycount.com/wiki/Category%3APropsModeling)
