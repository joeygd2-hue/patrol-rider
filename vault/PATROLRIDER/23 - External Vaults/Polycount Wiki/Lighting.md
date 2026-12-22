---
source: https://wiki.polycount.com/wiki/Lighting
revision: 9031
revision_date: 2026-08-07T13:25:10Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Lighting?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Lighting

All about lighting in games.

## Resources

<img src="images/Brian-leleux.jpg" title="brian-leleux.jpg" width="100" alt="brian-leleux.jpg" /> [Outdoor Lighting Process in UE4](http://polycount.com/discussion/comment/2441187/#Comment_2441187)

<img src="images/Zone-system.jpg" title="zone-system.jpg" width="100" alt="zone-system.jpg" /> [Useful lighting critique](http://polycount.com/discussion/comment/2394796/#Comment_2394796)

<img src="images/Lighting-cay.jpg" title="lighting-cay.jpg" width="100" alt="lighting-cay.jpg" /> [(UE4) Asylum Environment - Lighting Setup](http://polycount.com/discussion/comment/2394303/#Comment_2394303)

![](images/Dota2CharacterTextureGuide.png) [Dota 2 Character Texture Guide](https://help.steampowered.com/en/faqs/view/60E5-5E13-712C-5315) by Valve Software, from [Dota 2 Workshop](http://www.dota2.com/workshop/) shows how to use [ambient occlusion](Ambient%20occlusion%20map.md) and point light [bakes](Texture%20Baking.md) to create the diffuse texture. [image: Dota2CharacterTextureGuide.pdf](https://wiki.polycount.com/wiki/File:Dota2CharacterTextureGuide.pdf)(3MB pdf backup)

![](images/Lighting_marmoset.png) [Character Lighting Tutorial - Marmoset](http://www.marmoset.co/toolbag/learn/character-lighting) by *[Joe 'EarthQuake' Wilson](http://www.linkedin.com/in/earthquake)*

![](images/Lighting_bioshock_infinite.jpg) [BioShock Infinite Lighting](http://solid-angle.blogspot.se/2014/03/bioshock-infinite-lighting.html) by *[Steve Anichini](http://solid-angle.blogspot.se/)*

![](images/Lighting_vickery.png) [Practical Light and Color](http://www.thegnomonworkshop.com/store/product/185/Practical-Light-and-Color) (\$) by *Jeremy Vickery* - video by a lighting artist at Pixar

![](images/Lighting_yotbook.png) [Light for Visual Artists: Understanding & Using Light in Art & Design](http://www.amazon.com/Light-Visual-Artists-Understanding-Design/dp/185669660X/) (\$) by *Richard Yot*

![](images/Lighting_gurney.png) [Color and Light: A Guide for the Realist Painter](http://www.amazon.com/Color-Light-Guide-Realist-Painter/dp/0740797719/) (\$) by *James Gurney* - lighting from a painter's perspective, lavishly illustrated.

![](images/Lighting_alton.png) [Painting With Light](http://www.amazon.com/Painting-With-Light-John-Alton/dp/0520275845/) (\$) by *John Alton* - cinematographer's guide to lighting.

![](images/Lighting_birn.png) [Digital Lighting and Rendering](http://www.amazon.com/Digital-Lighting-Rendering-2nd-Edition/dp/0321316312) (\$) by *Jeremy Birn* - digital artist's guide to lighting.

![](images/Lighting_dejong.png) [The Hows and Whys of Level Design - Lighting](http://www.scribd.com/doc/4063526/Pages-From-TheHowsAndWhysOfLevelDesignSE-Lighting) (\$) by *[Sjoerd 'hourences' De Jong](http://www.hourences.com)*

![](images/Lighting_price.png) [Understanding Color](http://youtu.be/Qj1FK8n7WgY) by *Andrew Price* - video by a Blender artist, see also [the web page version](http://www.blenderguru.com/videos/understanding-colors/).

![](images/Lighting_richardyot.png) [LIGHT - a detailed tutorial](http://www.itchy-animation.co.uk/light.htm) by *[Richard Yot](http://www.itchy-animation.co.uk)*

![](images/Lighting_advlightakram.png) [Advanced Lighting Techniques](http://warpedspace.org/lightingT/part1.htm) by *[Amaan Akram](http://warpedspace.org)*

![](images/Lighting_dygert.png) [Lighting Basics and You...](http://www.polycount.com/forum/showthread.php?t=51209) thread on the Polycount Forum.

![](images/Lighting_3pointbirn.png) [Three-Point Lighting for 3D Renderings](http://www.3drender.com/light/3point.html) by *[Jeremy Birn](http://www.3drender.com)*

![](images/Lighting_psgarttutorial.png) [PSG Art tutorial](http://androidarts.com/art_tut.htm#light_stuff) by *Arne Niklas Jansson*

![](images/Lighting_lowel.png) [Foundations of Studio Lighting and Techniques](http://www.m.lowel.com/edu/foundations_of_lighting.html) by *[Lowel-Light Mfg.](http://www.m.lowel.com/)*

<img src="images/Lighting_lightingpixels.jpg" title="Lighting_lightingpixels.jpg" width="100" alt="Lighting_lightingpixels.jpg" /> [Tutorials: Does three point lighting suck?](http://lightingpixels.blogspot.com/2013/01/tutorials-does-three-point-lighting-suck.html) by *Edu Martin Julve*

## Global Illumination (GI)

GI calculates how light touches objects in a scene, and bounces off (or through) to illuminate other objects nearby. Because light is scattered by these bounces, GI renders soft shadows and colored light bleeding, creating more realistic lighting.

Global illumination is expensive to render, but there are various approximations in use in games rendering...

### Image Based Lighting (IBL)

Image based lighting surrounds the scene with a dome or sphere, which is mapped with an image. This image contributes lighting to everything inside it. Bright parts of the image create brighter lighting on the sides of objects that face that direction.

This is very fast to render, so it can be used in real-time.

IBL approximates global illumination, because the image can have multiple light sources, and can simulate light bouncing off distant surfaces to illuminate the scene objects. However it does not handle nearby light bounces... objects inside the scene don't bounce light onto each other.

Marmoset [Toolbag and Skyshop](http://www.marmoset.co/) are real-time rendering engines that use image based lighting.

### Voxel Cone-Tracing Global Illumination

[voxel cone-tracing GI discussion](http://www.polycount.com/forum/showthread.php?t=100642)

Recently attempted for the new Unreal Engine 4, but dropped due to the limitations of PlayStation 4 hardware.

### Spherical Harmonic Lighting (SH)

See [Wikipedia](http://en.wikipedia.org/wiki/Spherical_harmonic_lighting).

## Physically Based Rendering (PBR)

See [PBR](PBR.md).

## More Information

- [Next gen Lighting](http://www.polycount.com/forum/showthread.php?p=2031508) on the Polycount Forum.
- [:Category:Rendering](https://wiki.polycount.com/wiki/%3ACategory%3ARendering)
- [:Category:Shaders](https://wiki.polycount.com/wiki/%3ACategory%3AShaders)
- [AmbientOcclusionVertexColor](https://wiki.polycount.com/wiki/AmbientOcclusionVertexColor)
- [Concept_Fundamentals#Painting_Fundamentals](Concept%20Fundamentals.md#Painting_Fundamentals)
- [Glow](https://wiki.polycount.com/wiki/Glow)
- [SmoothingGroups](https://wiki.polycount.com/wiki/SmoothingGroups)
- [VertexNormal](VertexNormal.md)

------------------------------------------------------------------------

[Category:Lighting](https://wiki.polycount.com/wiki/Category%3ALighting) [Category:Discipline](https://wiki.polycount.com/wiki/Category%3ADiscipline)
