---
source: https://wiki.polycount.com/wiki/VertexNormal
revision: 8720
revision_date: 2019-09-29T16:29:31Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/VertexNormal?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# VertexNormal

Vertex normals are invisible lines pointing out of a 3D model's surface, at each vertex. The game compares these normals against a light's direction. If the light is directly facing a normal, the surface is brightest there. When a normal is facing away from a light, the surface doesn't get lit by it.

Game artists can manually alter the vertex normals to change the way an in-game mesh is lit, how it renders a reflection, how the fresnel falloff looks, etc. Any lighting effect that uses vertex normals can be tweaked by changing the model's vertex normals.

Some game engines do not import edited vertex normals. Check your engine's documentation, or try a quick test.

## What Is a Vertex Normal?

[FrostSoft: WHAT ARE VERTEX NORMALS (VNT documentation)](https://web.archive.org/web/20150716000012/http://frostsoft.blogspot.com/2012/01/what-are-vertex-normals.html)

[image: Image by [FrostSoft](https://wiki.polycount.com/wiki/File:https%3A//web.archive.org/web/20150716000012/http%3A//frostsoft.blogspot.com/2012/01/what-are-vertex-normals.html).](FrostSoft_doc-3.png "Image by FrostSoft.")  

## Model Seams

Game models are often cut apart into different segments, for example to allow a player to customize their character by swapping out different clothing models.

When a contiguous mesh is cut apart, the vertex normals along the edge usually change. Vertex normals are usually calculated automatically by the modeling software, to average out the local surface curvature. However this causes a shading seam along the cut, because the two models now have different vertex normals along their shared edge.

To help hide this artifact, the seams between the pieces are usually cut along natural seams, like the belt line, shoulders, neck, wrists. This doesn't hide all of the seams though.

Bent vertex normals can be used to hide these seams completely, by manually averaging the two models' edges together.

## Smoother Shading

See [Face weighted normals](Face%20weighted%20normals.md).

<figure>
<img src="images/Oliverio_bevel_normals.gif" title="Bending normals on bevelled models. From the tutorial Shading techniques Superspecular soft edges Image by Paolo Oliverio" />
<figcaption>Bending normals on bevelled models.<br />
From the tutorial <a href="http://deadlineproof.com/model-shading-techniques-soft-edge-superspecular/">Shading techniques Superspecular soft edges</a><br />
Image by <a href="http://deadlineproof.com/">Paolo Oliverio</a></figcaption>
</figure>

## Normal Mapping

Vertex normals have a strong influence on tangent-space [Normal maps](Normal%20map.md). Some game engines require a bit more geometry near areas that have a lot of change in angle (hard corners, etc.) otherwise the vertex normals [fight with the normal map](http://polycount.com/discussion/68173) and create shading errors. Careful [Topology](Topology.md) can minimize or avoid these errors altogether.

## Editing Normals

### 3ds Max

Vertex normals can be manually bent in 3ds Max by using the Edit Normals modifier. See the [3ds Max 2011 online help](http://docs.autodesk.com/3DSMAX/13/ENU/Autodesk%203ds%20Max%202011%20Help/files/WSf742dab04106313366400bf6112a1cea097-7f65.htm).

Vertex normals can also be modified by using *Smoothing Groups*, as long as the normals have not been edited by the Edit Normals modifier beforehand. See the [Smoothing Groups Tutorial](Smoothing%20Groups.md#Tutorials) by [Ben "poopinmymouth" Mathis](http://poopinmymouth.com).

Edited vertex normals are somewhat fragile in 3ds Max, they can be lost easily:

- <span style="color:green">If you use Editable Poly, activate Attach, and attach another model, the vertex normals will be kept. <span style="color:orange">However Editable Mesh - Attach will reset the normals.
- <span style="color:green">If you Attach multiple meshes together, make sure each has at least one edited normal. <span style="color:orange">Meshes without edited normals will have their vertex normals jumbled.
- <span style="color:green">If you Attach models that have been rotated, make sure to use Reset Xforms on them first. <span style="color:orange">Attaching a rotated model to another will skew all its edited normals.
- <span style="color:orange">If you use Detach to make a new Object, the detached object's vertex normals will be reset.
- <span style="color:orange">If you use Detach to create a new Element in the same object, the detached element's vertex normals will be reset.
- <span style="color:green">If you add an Edit Normals modifier and make the normals Explicit, then go below it in the modifier stack and Detach as an Element, the normals will be preserved. This works with Editable Mesh, Edit Mesh, Editable Poly, and Edit Poly.

### 3ds Max Tools

These are in order by date, older tools towards the bottom.

#### Vertex Normal Toolkit

2018 [Vertex Normal Toolkit](https://gumroad.com/l/VertexNormalToolkit) (\$) by [scgstudio](https://polycount.com/profile/scgstudio)

#### Normal Tools (WallWorm)

2017

[Normal Tools](http://dev.wallworm.com/topic/68/normal_tools.html) by [Shawn Olson](http://shawnolson.net/) is a set of tools integrated into the existing Edit Normals modifier as a new rollout. [Normal Tools for Max Released](http://polycount.com/discussion/138523/normal-tools-for-max-released) Polycount Forum thread.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Normaltools.png" title="normaltools.png" />
<figcaption>normaltools.png</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>Normal Tools interface in 3ds Max 2017.</p></td>
</tr>
</tbody>
</table>

#### Face Weighted Normals MAXScript

2015

[image: Face Weighted Normals](https://wiki.polycount.com/wiki/File:Modeling_FaceWeightedNormals.ms.zip) by [Juan 'monster' Martinez](http://www.juantwo.com/) is a 3ds Max MAXScript tool that selectively aligns the vertex normals for the largest polygons on a mesh. This means the smaller polygons act as the transition areas because usually the smaller polygons are thin bevels.

See the Polycount Forum thread [Skew you buddy! Making sense of skewed normal map details.](http://polycount.com/discussion/comment/2230470/#Comment_2230470)

#### Noors Normal Thief MAXScript

2014

[NoorsNormalThief](http://www.scriptspot.com/3ds-max/scripts/noors-normal-thief) by ["Noors"](http://polycount.com/profile/Noors) is a 3ds Max MAXScript tool that projects vertex normals from one model to another, automating what would otherwise be a tedious manual process. See the Polycount Forum thread [I've made a faster NormalThief](http://polycount.com/discussion/138828/ive-made-a-faster-normalthief).

The script is based on [NormalThief](http://www.scriptspot.com/3ds-max/scripts/normal-thief) written by [Mauricio B. Gehling](http://br.linkedin.com/pub/mauricio-b-gehling/1b/9b6/5b6), and on [SlideNormalThief](VertexNormal.md#Slide_Normal_Thief_MAXScript) by [Slide London](http://slidelondon.com/).

#### Weighted Vertex Normals

2014

[Weighted Vertex Normals](https://github.com/ByteHazard/wnormals) MAXScript by [Martijn Buijs](https://github.com/ByteHazard).

This MaxScript generates Weighted Vertex Normals for any arbitrary geometry.

'Weighting' of vertex normals means that each face normal contribution is scaled by a property of the triangle. This script uses the triangle surface area and corner angle as influences. The result of this is that a small triangle will have less influence on shading of its larger neighbor. Likewise, the neighbor will have larger influence on the shading of the smaller neighbor.

This effect is typically most visible on chamfered boxes, but enhances all types of geometry. All geometry with proper weighted vertex normals is mathematically guaranteed to produce more aesthetically appealing shading than the default 3dsmax generated vertex normals.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Wnormals.png" title="wnormals.png" />
<figcaption>wnormals.png</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>Image by <a href="https://github.com/ByteHazard">Martijn Buijs</a>.</p></td>
</tr>
</tbody>
</table>

#### Vertex Normals Stitcher

2013

[Vertex Normals Stitcher \| ScriptSpot](http://www.scriptspot.com/3ds-max/scripts/vertex-normals-stitcher)

This script averages vertex normals at the borders (Open Edges). It allows you to smooth surfaces after separating their vertices/edges/faces. For example after detaching faces or splitting edges. It still keeps hard edges if the object has multiple smoothing groups.

#### Slide Normal Thief MAXScript

2010

SlideNormalThief by [Slide London](http://slidelondon.com/) was a 3ds Max MAXScript tool that projects vertex normals from one model to another, automating what would otherwise be a tedious manual process.

SlideNormalThief is unfortunately no longer available on their website. However, [NoorsNormalThief](VertexNormal.md#Noors_Normal_Thief_MAXScript) is available, and runs faster too!

SlideNormalThief was based on a slower script called [NormalThief.ms](http://www.scriptspot.com/3ds-max/scripts/normal-thief) written by [Mauricio B. Gehling](http://br.linkedin.com/pub/mauricio-b-gehling/1b/9b6/5b6).

The *Reference Object* is the model you wish to copy vertex normals from, and the *Target Object* is the model that will get its normals bent to match. The two models should be superimposed on one another, the normals on the Target will be bent to match the nearest normals on the Reference. This is similar to the way [NormalMap](https://wiki.polycount.com/wiki/NormalMap) projection works, the copying is based off location in 3D space. The vertex counts of the two models don't need to match, but both models need to have an Edit Normals modifier applied.

#### GetVertNormalsFromFaces MAXScript

2010

![GetVertNormalsFromFaces](https://wiki.polycount.com/wiki/File:GetVertNormalsFromFace_0_2.ms.zip) by [Enrico 'SyncViewS' Gullotti](http://www.illusioncatalyst.com/) is a 3ds Max MAXScript tool that aligns all the vertex normals for the selected faces so they point perpendicular to their polygons. In other words, the same direction as the face normal would be facing. This is similar to the [mig Normal Tools](https://wiki.polycount.com/wiki/) option "Fillet Outside".

Once installed the script will be under the category *Normal Tools*, named *Get Vert Normals from Faces*. It works on Editable Poly objects only, and that must be the active modifier in the modifier stack. If an Edit Normals Modifier is not present, the script will add one right above Editable Poly. It should not mess with Smoothing Groups at all.

Go into Face sub-object level, make a face selection and run the script. Every time a normal is modified by the script, it is made Explicit to retain the modifications. At the end the script will switch back to the base Editable Poly modifier and re-enter Face sub-object level (even if other modifiers are present in the stack). If you want to revert back to the original default normals, add an Edit Normals Modifier and reset the normals.

See the Polycount Forum thread [Editing vertex normals in Max, got scripts?](http://polycount.com/discussion/comment/1199836/#Comment_1199836).

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/GetVertNormalsFromFaces.jpg" title="GetVertNormalsFromFaces.jpg" />
<figcaption>GetVertNormalsFromFaces.jpg</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>What GetVertNormalsFromFaces does.</p></td>
</tr>
</tbody>
</table>

#### AverageNormal MAXScript

2010

![AverageNormal](https://wiki.polycount.com/wiki/File:AverageNormal.mcr.zip) by [Mathieu 'zOffTy' Jacquin](http://mathieujacquin.free.fr/) is a 3ds Max MAXScript tool that averages all the vertex normals for the selected coplanar faces, so they their normals all point in the same direction.

#### Normal Thief MAXScript

2004

[NormalThief.ms](http://www.scriptspot.com/3ds-max/scripts/normal-thief) by [Mauricio B. Gehling](http://br.linkedin.com/pub/mauricio-b-gehling/1b/9b6/5b6) is a 3ds Max MAXScript tool that projects vertex normals from one model to another, automating what would otherwise be a tedious manual process.

Faster versions of this script have since been made, see [VertexNormal#Slide_Normal_Thief_MAXScript](VertexNormal.md#Slide_Normal_Thief_MAXScript) and [VertexNormal#Noors_Normal_Thief_MAXScript](VertexNormal.md#Noors_Normal_Thief_MAXScript).

### Cinema 4D

- [FrostSoft: VERTEX NORMAL TOOL PLUGIN](http://frostsoft.blogspot.com/2012/01/vertex-normal-tool-plugin.html) allows the editing of vertex normals in Cinema 4D.

[image: Vertex Normal Tool plugin for Cinema 4D. Image by [FrostSoft](https://wiki.polycount.com/wiki/File:http%3A//frostsoft.blogspot.com/2012/01/what-are-vertex-normals.html).](FrostSoft_VNT_banner.png "Vertex Normal Tool plugin for Cinema 4D. Image by FrostSoft.")  

- [Add Normals plugin](https://skinprops.com/addnormals.php) explicitly creates the Normals Tag for each vertex, allowing the export (but not editing) of explicit normals.

<!-- -->

- [Cinema 4d tips and tricks thread](http://polycount.com/discussion/60571) from the Polycount Forums.

<!-- -->

- [CINEMA 4D Import Conversion System by Okino Computer Graphics](http://www.okino.com/conv/imp_c4d_selective.htm) has in-depth information about vertex normal support in Cinema 4D

### Maya

Vertex normals can be adjusted in Maya by using the [Normals tools in the Polygons menu](http://download.autodesk.com/us/maya/2011help/files/Editing_polygons_Edit_the_vertex_normals_to_affect_polygon_shading.htm) (Maya 2011 online help).

#### Transfer Attributes

Vertex normals can also be baked from one model to another by using [Transfer Attributes](http://download.autodesk.com/us/maya/2011help/files/Mesh__Transfer_Attributes.htm).

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Maya_transferattributes.jpg" title="maya_transferattributes.jpg" />
<figcaption>maya_transferattributes.jpg</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>"Transfer Attributes" in Maya can be used to copy vertex normals from a dome to a tree.<br />
Select the dome, then the tree, then choose Mesh &gt; Transfer Attributes, and enable only Vertex Normals.<br />
Image by <a href="http://polycount.com/profile/callebo">'callebo'</a>.</p></td>
</tr>
</tbody>
</table>

#### FaceNRMtoVert

["passerby"](http://polycount.com/profile/passerby) wrote a melscript that does a similar function as the [GetVertNormalsFromFace](https://wiki.polycount.com/wiki/) maxscript.

    <nowiki>#!highlight csharp
    global proc FaceNRMtoVert() {


        string $Fs[] = `filterExpand -sm 34`;
        select -cl;
        for ($F in $Fs) {
            select -r $F;
            string $normals[] = `polyInfo -faceNormals`;
            string $buffer[];
            tokenize $normals[0] $buffer;
            
            float $plane[3];
            $plane[0] = $buffer[2];
            $plane[1] = $buffer[3];
            $plane[2] = $buffer[4];  
            PolySelectConvert 3;
            polyNormalPerVertex -xyz $plane[0] $plane[1] $plane[2];
            }
    }
    </nowiki>

For more info see the Polycount forum thread [GetVertNormalsFromFace script for maya](http://polycount.com/discussion/comment/1584696/#Comment_1584696).

#### froTools Orient Constraint Normals

- [froTools 3.2 : new enhanced UI and tools](http://www.froyok.fr/blog/2012-12-frotools-3-2-new-enhanced-ui-and-tools)

#### mig Normal Tools

The [mig Normal Tools](http://cmcproductions.co.uk/files/migNormalTools.mel) is a collection of MEL scripts for editing vertex normals in Maya.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/MigNormalToolsUI.png" title="migNormalToolsUI.png" />
<figcaption>migNormalToolsUI.png</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>Interface for the mig Normals Tools MEL scripts. Scripts by <a href="http://migugi.net/">Mika Göös</a>.</p></td>
</tr>
</tbody>
</table>

### Modo

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="images/Chai_bentnormals.jpg" title="chai_bentnormals.jpg" />
<figcaption>chai_bentnormals.jpg</figcaption>
</figure></td>
</tr>
<tr class="even">
<td><p>Baking normals in modo, using the <a href="http://forums.luxology.com/topic.aspx?f=37&amp;t=41509">pipelineIO plugin</a>.<br />
Image by <a href="http://www.svartberg.com/">Ariel Chai</a>.</p></td>
</tr>
</tbody>
</table>

## More Information

- [Foliage](https://wiki.polycount.com/wiki/Foliage)
- [Foliage Vertex Color](Foliage%20Vertex%20Color.md)
- [Normal map](Normal%20map.md)
- [Smoothing Groups](Smoothing%20Groups.md)
- [Vertex color](Vertex%20color.md)

------------------------------------------------------------------------

[Category:CharacterModeling](https://wiki.polycount.com/wiki/Category%3ACharacterModeling) [Category:EnvironmentModeling](https://wiki.polycount.com/wiki/Category%3AEnvironmentModeling) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique) [Category:EnvironmentFoliage](https://wiki.polycount.com/wiki/Category%3AEnvironmentFoliage)
