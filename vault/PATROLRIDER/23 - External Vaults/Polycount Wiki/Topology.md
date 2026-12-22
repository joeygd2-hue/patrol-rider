---
source: https://wiki.polycount.com/wiki/Topology
revision: 8471
revision_date: 2017-03-07T13:54:22Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Topology?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Topology

Topology is the layout of a model, how the vertices and edges are placed to create the mesh surface.

Good topology is essential if you want fast framerates (realtime) and good deformation (both realtime and pre-rendered). For realtime rendering, bad topology can also create rendering problems, see [GameRenderingTerminology](https://wiki.polycount.com/wiki/GameRenderingTerminology).

- [BodyTopology](https://wiki.polycount.com/wiki/BodyTopology)
- [FaceTopology](https://wiki.polycount.com/wiki/FaceTopology)
- [Limb Topology](https://wiki.polycount.com/wiki/Limb_Topology)
- [ShoulderTopology](https://wiki.polycount.com/wiki/ShoulderTopology)
- [SphereTopology](https://wiki.polycount.com/wiki/SphereTopology)

## Rendering Topology Examples

Examples of mesh topology used for rendering, as in film.

- [Hippydrome: Articulation - Modeling and Theory](http://www.hippydrome.com/) by Brian Tindall, Character Technical Director at Pixar
- [gotwires.blogspot.de](http://gotwires.blogspot.de/) Got Wires is all about Subdivision Modeling: Video Tutorials, Sub-D Wires and Modeling Resources.
- [Reference Topology Research](https://www.pinterest.com/search/pins/?q=Reference%3A%20Topology%20Research) - Pinterest album.
- [image: SubdivisionModelingDotCom_Topology-Head.pdf](https://wiki.polycount.com/wiki/File:SubdivisionModelingDotCom_Topology-Head.pdf) (8MB PDF) - visual summary of the old CGTalk [Topology research](http://forums.cgsociety.org/showthread.php?f=25&t=38469) thread, from [Alexander 'mister3d' Alexandrov](http://mister3d.cgsociety.org/gallery/) on the SubDivisionModeling.com forum
- [Body topology](http://forums.cgsociety.org/showthread.php?f=7&t=108412) CGTalk thread started by [Steven Stahlberg](http://www.androidblues.com/)
- [HDRI_3D_Issue_8_-_Go_With_the_Flow.pdf (PDF on the Polycount wiki)](https://wiki.polycount.com/wiki/File:HDRI_3D_Issue_8_-_Go_With_the_Flow.pdf) (2MB PDF)[Go With the Flow](http://www.pushingpoints.com/?p=881) tutorial by [William 'proton' Vaughan](http://www.pushingpoints.com)
- [Dave K's Poly Head Modeling Tutorial](http://www.thehobbitguy.com/tutorials/polymodeling/index.html) by [Dave Komorowski](http://www.thehobbitguy.com)
- [SubdivisionSurfaceModeling#Primers](https://wiki.polycount.com/wiki/SubdivisionSurfaceModeling)

## Realtime Topology Examples

Examples of mesh topology used for real-time 3D, as in 3D games.

- [Testing the new DX11 features of ma2013.5](http://www.polycount.com/forum/showthread.php?t=117608), [Youtube timelapse](http://www.youtube.com/watch?v=L5fOwSmSaW8) - Paul Tosca has released the source files for his Nyra character "to help others that might be on the road to becoming game character artists and want to check out the model/textures/psd layout".
- [Low Polygon Joints - What is the best way?](http://www.polycount.com/forum/showthread.php?t=61079) from the Polycount Forum.
- [Street Cop Workflow](http://en.9jcg.com/comm_pages/blog_content-art-180.htm) by [Mashru Mishu](http://www.fx81.com/).
- [Face Topology \[Community Breakdown](http://www.polycount.com/forum/showthread.php?t=80005) \] thread on the Polycount Forum.
- [Ancient-Pig's basic deformation tutorial](http://www.pig-brain.com/tutorials/tut02-01/) by [Jonathan 'Ancient-Pig' Rush](http://pig-brain.com).
- [shoulders from japan](http://www.polycount.com/forum/showthread.php?t=46031) from the Polycount Forum.
- [Low-Poly Thread](http://www.polycount.com/forum/showthread.php?t=41232) from the Polycount Forum.
- [Allods Online ingame artwork](http://www.polycount.com/forum/showthread.php?t=74450) from the Polycount Forum.

## Principles of Topology

Mastering good mesh flow takes time to learn. Just like any other discipline, learning about good topology usually requires making the mistakes yourself in order to experience first-hand what the results are, so you understand how important it is to avoid them next time. Most people learn by doing. Reading and research is very important, but after all the reading, make sure you attempt to do it. Nothing beats hands-on learning, and repetition.

In-game models should be optimized to create a good silhouette, define edge-loops for better deformation, minimize extreme changes between [VertexNormals](VertexNormal.md) for better shading, and allow for good [UV seams](Texture%20Coordinates.md).

You can start with the 2nd subdivision level of your [digital sculpt](https://wiki.polycount.com/wiki/DigitalSculpting), or in some cases with the [BaseMesh](https://wiki.polycount.com/wiki/BaseMesh). Then you can just collapse edge loops or cut in new edges to add/remove detail as necessary. Or you can [re-toplogize](ReTopologyModeling.md) from scratch if that works better for you.

### Topology Types

Are you creating a base mesh for subdividing in Mudbox or Zbrush? Or are you modeling a low-poly model? Or is it going to be a base for modeling a subdivision surface model? Each has different needs in terms of topology.

- If you're going into ZBrush, then you want to use quads as much as possible, to avoid pinching as you sculpt.
- If you're modeling a low-poly game-ready mesh, then triangles are fine, but you want every edge to be there for a reason.
- If you're making a [subdivision surface](https://wiki.polycount.com/wiki/SubdivisionSurfaceModeling) model, then proper edge loops are crucial. Subdivision tends to highlight every deficiency in your technique.

### Deformation

Vertices and edges need to be in certain places to give good bending/compressing/stretching when the model is skinned or morphed. Topology is the most important where the model has to deform the most: crotch/hips/butt, shoulders/armpits, mouth corners/cheeks, knees, elbows, hands/fingers. For examples and discussions, see [BodyTopology](https://wiki.polycount.com/wiki/BodyTopology), [FaceTopology](https://wiki.polycount.com/wiki/FaceTopology), [Limb Topology](https://wiki.polycount.com/wiki/Limb_Topology), [ShoulderTopology](https://wiki.polycount.com/wiki/ShoulderTopology).

### Manifold Surfaces

Avoid T-vertices, doubled faces, gaps, flipped faces, internal unseen faces, floating vertices, etc.

### Poles

Poles can create dimples or bumps in a subdivided surface, they should be placed in flatter areas to hide them, and are best kept away from areas that deform. See [The Pole](http://www.subdivisionmodeling.com/forums/showthread.php?t=907) and [The Pole - revised](http://www.subdivisionmodeling.com/forums/showthread.php?t=8000) from the Subdivision modeling forum. See also [Help with poles](http://www.polycount.com/forum/showthread.php?p=1247603) from the Polycount forum.

### Polygon Density

Add more polygons where there's curvature, less where it's straight, but balance this by the needs of the other priniciples.

### Silhouette

Polygons define the shape of the model, don't waste polys where they don't add to the silhouette, depending on the requirements of the other priniciples.

### Vertex Splits

See [GameRenderingTerminology](https://wiki.polycount.com/wiki/GameRenderingTerminology)\#Vertex_Splits

### Vertex Normals

See [VertexNormal](VertexNormal.md)

## More Information

- [BaseMesh](https://wiki.polycount.com/wiki/BaseMesh)
- [Character Modeling](https://wiki.polycount.com/wiki/Character_Modeling)
- [DigitalSculpting](https://wiki.polycount.com/wiki/DigitalSculpting)
- [ReTopologyModeling](ReTopologyModeling.md)
- [Subdivision Surface Modeling](Subdivision%20Surface%20Modeling.md)

------------------------------------------------------------------------

[Category:Topology](https://wiki.polycount.com/wiki/Category%3ATopology) [Category:CharacterModeling](https://wiki.polycount.com/wiki/Category%3ACharacterModeling) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:Environment](https://wiki.polycount.com/wiki/Category%3AEnvironment) [Category:Character](https://wiki.polycount.com/wiki/Category%3ACharacter) [Category:Props](https://wiki.polycount.com/wiki/Category%3AProps)
