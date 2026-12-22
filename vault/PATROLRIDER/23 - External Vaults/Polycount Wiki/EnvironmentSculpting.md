---
source: https://wiki.polycount.com/wiki/EnvironmentSculpting
revision: 8971
revision_date: 2024-11-27T13:36:54Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/EnvironmentSculpting?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# EnvironmentSculpting

Environment sculpting is the process of creating a high-resolution 3D model with a series of painting strokes, using [3D sculpting software](https://wiki.polycount.com/wiki/Tools). Usually the details from these models are [baked](Texture%20Baking.md) into a [Normal map](Normal%20map.md) for a lower-resolution in-game model.

\_\_TOC\_\_

## Sculpting Tiled Maps

Sculpting techniques for creating tiled [normal maps](Normal%20map.md) and [displacement maps](https://wiki.polycount.com/wiki/DisplacementMap).

### Tiled Cliffs and Grounds

<img src="images/Jacobnorris_ground.jpg" title="jacobnorris_ground.jpg" width="120" alt="jacobnorris_ground.jpg" /> [Muddy/wet/grassy/rocky/watery/many things ground](http://www.polycount.com/forum/showthread.php?p=2107745#post2107745) walkthrough by [Jacob "jacob07777" Norris](http://www.purepolygons.com/).

<img src="images/Boyo_tut_08.jpg" title="boyo_tut_08.jpg" width="120" alt="boyo_tut_08.jpg" /> [Tiled rock wall tutorial](http://www.polycount.com/forum/showpost.php?p=1920041&postcount=51) by [Mathieu "Boyo" Gasperin](http://www.boyoart.com/).

<img src="images/Xvampire_cliffsculpt.jpg" title="xvampire_cliffsculpt.jpg" width="120" alt="xvampire_cliffsculpt.jpg" /> [Tutorial Tiling cliff/rock for zbrush](http://www.polycount.com/forum/showthread.php?t=138860) by [Arif "xvampire" Pribadi](http://arifcreations.com/blog/2012/01/21/tileable-rock-texture-in-zbrush/).

<img src="images/FannyVergne_tutorial_coal.jpg" title="FannyVergne_tutorial_coal.jpg" width="120" alt="FannyVergne_tutorial_coal.jpg" /> [Zbrush/Photoshop stylized tiled texture workflow](http://fafart.blogspot.fr/p/tutorial.html) - by [Fanny "Faf" Vergne](http://fafart.blogspot.fr/). From the Polycount Forum thread [Texturing - Siege Of Orgrimmar - WOW](http://www.polycount.com/forum/showthread.php?t=125737).

<img src="images/Sculpt_rogelio.png" title="sculpt_rogelio.png" width="120" alt="sculpt_rogelio.png" /> [The Last of Us Art dump / Rogelio Olguin](http://www.polycount.com/forum/showthread.php?t=122359) - by [Rogelio 'rogelio' Olguin](http://rogelioolguin.wordpress.com/), a Naughty Dog artist working on The Last of Us. See also [TheLastOfUsTerrain](https://wiki.polycount.com/wiki/TheLastOfUsTerrain).

<img src="images/Sculpt_m4dcow.png" title="sculpt_m4dcow.png" width="120" alt="sculpt_m4dcow.png" /> [Solutions for sculpting tileable textures (other than bricks) in zbrush 4](http://www.polycount.com/forum/showthread.php?t=84643) - Zbrush method to tile using an imported mesh and brushes with [WrapMode](https://wiki.polycount.com/wiki/WrapMode).

<img src="images/Sculpt_rooz3d.png" title="sculpt_rooz3d.png" width="120" alt="sculpt_rooz3d.png" /> [Rock sculpting videos](http://www.youtube.com/user/rooz3d#p/u) (silent timelapse) - by [Behrooz 'rooz3d' Roozbeh](http://www.rooz3d.com), a Naughty Dog artist working on Uncharted 2.

<img src="images/Sculpt_khalamea.png" title="sculpt_khalamea.png" width="120" alt="sculpt_khalamea.png" /> [Temple Interior tiling texture process](http://www.polycount.com/forum/showthread.php?p=1162492#post1162492) - by [Nicole 'Khalamea' Tan](http://nicole-tan.com/)

<img src="images/Sculpt_shepherdtilingmeshes.png" title="sculpt_shepherdtilingmeshes.png" width="120" alt="sculpt_shepherdtilingmeshes.png" /> [Creating Perfectly Tiling Meshes in Zbrush for use in Videogame Environments](http://osart3d.wordpress.com/home-page/tutorial-creating-perfectly-tiling-meshes-in-zbrush-for-use-in-videogame-environments/) - by [Owen 'SHEPEIRO' Shepherd](http://osart3d.wordpress.com/). Using ZBrush's 2.5D canvas to tile stamped meshes, then using Maya to model tilable geometry.

<img src="images/Sculpt_henrichsmudboxtilingstone.png" title="sculpt_henrichsmudboxtilingstone.png" width="120" alt="sculpt_henrichsmudboxtilingstone.png" /> [Tileable Stone in Mudbox](http://saschahenrichs.blogspot.com/2009/11/here-another-tutorial-concerning.html) - by [Sascha Henrichs](http://saschahenrichs.blogspot.com/). Sculpting in Mudbox, loading the displacement map in Photoshop for the offset filter, then fixing the seams with more sculpting in Mudbox.

<img src="images/Sculpt_jamesonzbrushtilingstone.png" title="sculpt_jamesonzbrushtilingstone.png" width="120" alt="sculpt_jamesonzbrushtilingstone.png" /> [Tiling Rock Tutorial in Zbrush](http://stephenjameson.com/tutorials/tiling-rock-tutorial/) - by [Stephen Jameson](http://stephenjameson.com/). Sculpting in Zbrush, loading the normal map in Photoshop for the offset filter, then fixing the seams in Photoshop.

<img src="images/Sculpt_ricezbrushtiling.png" title="sculpt_ricezbrushtiling.png" width="120" alt="sculpt_ricezbrushtiling.png" /> [Tiling Rock Wall in Zbrush and Crazybump](http://www.polycount.com/forum/showpost.php?p=1214618&postcount=56) - by [Bobby 'crazyeyes' Rice](http://bobbyrice.blogspot.com/). Creating displacement map in Crazybump, then sculpting in Zbrush.

![](images/Sculpt_marino.png) [(Tutorial) Tileable Textures](http://www.polycount.com/forum/showthread.php?t=95166) - by [Sean 'Oniram' Marino](http://www.seanmarino.com/). Video tutorials using 3ds Max, Zbrush, Xnormal, and UDK to generate tiled stone textures.

![](images/Sculpt_beyer.png) [Tiling Rock Wall Tutorial](https://wiki.polycount.com/wiki/TilingRockWallBeyer) - by [Hugo 'bugo' Beyer](http://raveal.net/p/25976)

![](images/Sculpt_sltrOlsson.png) [Gravel Texture with Maya Dynamics](http://www.polycount.com/forum/showthread.php?p=1288881#post1288881) - by [Valdemar 'sltrOlsson' Nyhlén](http://www.linkedin.com/in/sltrolsson). Using Maya Dynamics to drop stones into a container and create a tiling gravel texture.

### Tiled Bricks

[Zbrush and Substance Designer workflow by Bardler](http://polycount.com/discussion/comment/2476046/#Comment_2476046)

<img src="https://wiki.polycount.com/wiki/File:GeorgeSokol_zbrushtilingoffsetsubtools_tut_fullres.jpg" title="GeorgeSokol_zbrushtilingoffsetsubtools_tut_fullres.jpg" width="120" alt="GeorgeSokol_zbrushtilingoffsetsubtools_tut_fullres.jpg" /> [Tiled Sculpts in Zbrush Using Offset SubTools](http://georgesokol.blogspot.com/2014/06/tiled-sculpts-in-zbrush-using-offset.html) - by [George "gsokol" Sokol](http://www.georgesokol.com/).

<img src="images/Envblog.jpg" title="envblog.jpg" width="120" alt="envblog.jpg" /> [Environment Art Blog](https://environmentart.wordpress.com/) - by [Richard 'pipes' Piper](http://www.richardpipespiper.com/) and [Rogelio 'rogelio' Olguin](http://onlinewarriors.beyondunreal.com/), also see the [Polycount Forum thread](http://www.polycount.com/forum/showthread.php?t=143337).

![](images/Sculpt_IFoughtABear.png) [ZBrush Tiling Sculpts](http://www.polycount.com/forum/showthread.php?t=126224) - Zbrush methods to tile directly on a tool using brushes. One uses a double-size sculpt, the other uses [WrapMode](https://wiki.polycount.com/wiki/WrapMode).

![](images/Sculpt_robsonmudboxtiling.png) [Mudbox Basics \> Sculpt or paint on a tiling plane](http://download.autodesk.com/global/docs/mudbox2013/en_us/index.html?url=files/GUID-B317C4E5-9E09-4332-AD52-8908F6EB18C3.htm,topicNumber=d30e6292) - Mudbox has a Tiling Plane primitive for easy tiled sculpting.

![](images/Sculpt_mosesian.png) [Pixologic - ZBrush - ZClassroom Digital Sculpting - Environments With Tate Mosesian](http://pixologic.com/zclassroom/workshop/environments-with-tate-mosesian) . Video tutorial from Pixologic about using Zbrush to create tiled textures, by the Lead Environment Artist at [Naughty Dog](http://www.naughtydog.com/).

![](images/Sculpt_pixologictileable.png) [Pixologic Release - Learning Series: Tileable Textures](http://www.zbrushcentral.com/showthread.php?34651-Pixologic-Release-Learning-Series-Tileable-Textures). Video tutorial from Pixologic about using Zbrush to create tiled textures. Includes a free ZScript called Layer Shift that will enable you to shift all layers on your canvas half the width or height of your canvas (similar to the Offset [Photoshop filter](https://wiki.polycount.com/wiki/PhotoshopTools)).

![](images/Sculpt_3dmotivetiled.png) [Tileable textures with Zbrush](https://www.3dmotive.com/f101301/) (\$) - by [Ryan James Smith](http://technical-eden.blogspot.com/). (\$) 3dmotive tutorial about creating tiled pavers with 3ds Max, Zbrush, and Photoshop.

![](images/Decals_crytek.png) [Using Decals for Destroyed Structures](http://freesdk.crydev.net/display/SDKDOC3/Using+Decals+for+Destroyed+Structures) - from the [CryENGINE Art Asset Creation Guide](http://freesdk.crydev.net/display/SDKDOC3/Home). Using alpha blended decals for broken concrete edges.

![](images/Decals_nyhlen.png) [Broken concrete for CE3 (Tutorial)](http://www.polycount.com/forum/showthread.php?t=100867) - by [Valdemar 'sltrOlsson' Nyhlén](http://vnyhlen.se/). Video tutorials using Zbrush and Maya to generate tiled maps for broken concrete edges.

![](images/Sculpt_mathiascadyck.png) [Floor Baking Tutorial](http://mathiascadyck.blogspot.com/2011/01/test-6.html) - by [Mathias 'MrFrags' Cadyck](http://www.polycount.com/forum/member.php?u=31456). Designing, modeling, baking, and texturing a stone floor texture, using Maya, Zbrush, Xnormal, and Photoshop.

![](images/Sculpt_glynnsmithwall.png) [Modular brick wall tiling](http://boards.polycount.net/showthread.php?p=1101338#post1101338) - by [Glynn Smith](http://iamglynnsmith.com/). Tips and screenshots for sculpting modular brick walls.

![](images/Sculpt_johnstonegears2modular.png) [Gears of War 2 modular modeling](https://polycount.com/discussion/62114/gears2-environment-art/p1) - by [Kevin Johnstone](http://wiki.polycount.com/wiki/Rorshach), [+ more info](https://polycount.com/discussion/comment/924738/#Comment_924738), [+ even more info](https://polycount.com/discussion/comment/925346/#Comment_925346). Tips and screenshots of using the grid for modular work.

![](images/Sculpt_eulaerswall.png) [Generic wall tutorial](http://www.brameulaers.net/tutorials/generic_wall_tutorial/generic_wall_tutorial.html) - by [Bram 'Peris' Eulaers](http://www.brameulaers.net). Using 3ds Max and Mudbox to sculpt tilable [modular sections](https://wiki.polycount.com/wiki/%3ACategory%3AEnvironmentModularity) for a stone wall.

## Sculpting Individual Objects

Sculpting techniques for creating individual non-tiling meshes.

### Bricks and Tiles

![](images/Sculpt_castillo.png) [UDK - Tristram Tunnels Test](http://www.polycount.com/forum/showthread.php?p=1139967#post1139967) - by [Travis 'Darkrusader' Castillo](http://darkrusaderdesigns.com/). Painterly style sculpting and texturing using ZBrush, 3ds Max, and UDK.

![](images/Sculpt_michaelvicente.png) [Orb - My work on Crasher](http://www.polycount.com/forum/showthread.php?p=1321690#post1321690) - by [Michael 'Orb' Vicente](http://orbart.free.fr/). Painterly style sculpting and texturing.

![](images/Sculpt_allardjulien.png) [my work at PI](http://www.polycount.com/forum/showthread.php?t=88996) - by [Allard 'Alloa' Julien](http://gulienallard.free.fr). Painterly style sculpting and texturing.

![](images/Sculpt_ardolinoproceduralwall.png) [Stone Placement Tools script for 3dsmax](http://www.scriptspot.com/3ds-max/scripts/stone-placement-tools) - by [Alessandro Ardolino](http://www.aardolino.com/). A scripted tool for creating stone walls and floors in 3ds max.

![](images/Sculpt_manjuriantile.png) [Tiles for normal map in Zbrush 3.5](http://www.youtube.com/watch?v=1ZbjZDh6fbs) - by ['manjurian'](http://www.youtube.com/user/manjurian). Silent timelapse showing the sculpting of a section of distressed tiles, with grout.

### Metal

![](images/Sculpt_plunqironworks.png) [ZSketch Ironworks](http://www.youtube.com/watch?v=yjaoAnJGyMA) - by ['plunq'](http://www.youtube.com/user/plunq). Silent timelapse showing the sculpting of a wrought iron screen, from reference.

![](images/Sculpt_weldseams.png) [Weld Seams](http://www.polycount.com/forum/showthread.php?t=62214). Thread on Polycount about modeling weld seams.

### Rock and Stone

![](images/Sculpt_hoz.png) [Rubble Breakdown](http://www.michalhoz.com/#!tutorials/c1p93) by [Michal '\_Michal\_' Hoz](http://www.michalhoz.com/)

![](images/Sculpt_rocksthread.png) [Rawk - Post any rocks you make here!](http://www.polycount.com/forum/showthread.php?t=125857) Polycount Forum thread

![](images/Sculpt_beyer2.png) [Zbrush Video Rock Formation tutorial](http://www.polycount.com/forum/showthread.php?t=110812) - by [Hugo 'bugo' Beyer](http://raveal.net/p/25976). Two video tutorials about sculpting layered rocks with ZBrush.

![](images/Sculpt_castillo2.png) [UDK - Tristram Tunnels Test](http://www.polycount.com/forum/showthread.php?p=1143296#post1143296) - by [Travis 'Darkrusader' Castillo](http://darkrusaderdesigns.com/). Sculpting a stone figure using ZBrush, 3ds Max, and UDK.

![](images/Sculpt_joshjay.jpg) [ZBrush 3 Poly Painting Tutorial I](http://picasaweb.google.com/TheEnolaJay/ZBrush3PolyPaintingTutorialI) - by [Josh Jay](http://gearsofwar.xbox.com/Templates/Secondary.aspx?id=152). Using ZBrush, 3ds Max, and Xnormal to sculpt a rock model.

![](images/Sculpt_yeramian.png) [Quickly Making Large Scale Rubble](http://vimeo.com/21600799) - by Timothee Yeramian. Using 3ds max procedurals to quickly sculpt a concrete chunks.

![](images/Sculpt_rockmodelingapproaches.png) [Rock modeling approaches](http://boards.polycount.net/showthread.php?t=50160) - Polycount Forum thread. A variety of approaches for sculpting individual rocks and tilable cliffs.

![](images/Sculpt_henrichsproceduralstone.png) [3dsmax Environment Modeling \#1 Procedural Stone](http://saschahenrichs.blogspot.com/2010/03/3dsmax-environment-modeling-1.html) - by [Sascha Henrichs](http://saschahenrichs.blogspot.com/). Using 3ds max procedural modifiers and maps to sculpt a sandstone rock, and easily create multiple variations.

![](images/Sculpt_ardolinoproceduralstone.png) [Rock Generator script for 3dsmax](http://www.scriptspot.com/3ds-max/scripts/rock-generator) - by [Alessandro Ardolino](http://www.aardolino.com/). A scripted tool for creating rocks in 3ds max, inspired by Sascha Henrichs' tutorial.

![](images/Sculpt_amorimstone.png) [Stone Tutorial](http://edgesize.com/stoneTUT.php) - by [Pedro 'bitmap' Amorim](http://edgesize.com). Sculpting a rock using Modo, ZBrush, Meshlab, and Photoshop.

![](images/Sculpt_christopher.png) [Rock Sculpting Tutorial](http://www.jmchristopher.com/portfolio/rockTutorial/rockTutorial.html) - by [Jacob M. Christopher](http://www.jmchristopher.com). Sculpting unique non-tiled rock forms with Maya, ZBrush, Photoshop, and Unreal.

### Wood

![](images/Sculpt_philipkwood.png) [Rough Wood Planks Tutorial](http://www.philipk.net/tutorials/materials/woodrough/woodrough.html) - by [Philip 'Philipk' Klevestav](http://www.philipk.net). Sculpting and painting a rough wood texture using Zbrush, 3ds Max and Photoshop. More sculpting tutorials at <http://www.philipk.net/tutorials/materials/materials.html>.

![](images/Sculpt_henrichsenvironment.png) [Sculpting for environment stuff - video tutorials](http://boards.polycount.net/showthread.php?t=67362) - by [Sascha Henrichs](http://saschahenrichs.blogspot.com/). Sculpting a wooden plank, a sandstone rock, and a tiled cliff.

## More Information

- [Free Custom Zbrush Brushes](http://www.polycount.com/forum/showthread.php?t=96425) by [Michael Dunnam](http://www.michaeldunnam.com/)
- [3D Sculpting Software](https://wiki.polycount.com/wiki/Tools)
- [BaseMesh](https://wiki.polycount.com/wiki/BaseMesh)
- [:Category:Topology](https://wiki.polycount.com/wiki/%3ACategory%3ATopology)
- [CharacterSculpting](https://wiki.polycount.com/wiki/CharacterSculpting)
- [MultiTexture](https://wiki.polycount.com/wiki/MultiTexture)
- [ReTopologyModeling](ReTopologyModeling.md)
- [SubdivisionSurfaceModeling](https://wiki.polycount.com/wiki/SubdivisionSurfaceModeling)

------------------------------------------------------------------------

[Category:Environment](https://wiki.polycount.com/wiki/Category%3AEnvironment) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:EnvironmentTexturing](https://wiki.polycount.com/wiki/Category%3AEnvironmentTexturing) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique)
