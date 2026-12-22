---
source: https://docs.blender.org/manual/en/latest/modeling/meshes/editing/mesh/cleanup.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

# Clean Up

These operators can automatically clean up certain types of messy geometry.

## Delete Loose

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Delete Loose`

</div>

Deletes the selected vertices, edges, and optionally faces that aren't connected to anything.

## Decimate Geometry

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Decimate Geometry`

</div>

Reduces the face count of the selected geometry while minimizing shape changes.

Ratio  
The target triangle count ratio. For example, enter 0.4 to keep collapsing edges until the triangle count is 40% of the original.

Vertex Group  
Use the active vertex group when choosing which edges to collapse. The higher the vertex weights for an edge, the more likely it is to be chosen, even taking priority over "better" (shorter) candidates.

Weight  
Factor by which to multiply the vertex weights.

Invert  
Inverts the vertex weights, making edges with *lower* weights get collapsed first.

Symmetry  
Maintain symmetry on either the *X*, *Y*, or *Z* axis.

<div class="seealso">

The decimate in *Collapse* mode performs the same operation non-destructively.

</div>

## Degenerate Dissolve

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Degenerate Dissolve`

</div>

Collapses any selected edges that are shorter than a certain length. This also results in the removal of small faces.

If two vertices are near to each other but are not connected by an edge, they will not be merged; see Merge By Distance for an alternative.

Merge Distance  
Edges shorter than this length will be collapsed.

## Limited Dissolve

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Limited Dissolve`

</div>

See bpy.ops.mesh.dissolve_limited.

## Make Planar Faces

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Make Planar Faces`

</div>

Flattens the selected faces.

Factor  
The flattening strength for each iteration. Note that even a value of 1 may not be enough to get faces perfectly flat -- increase the *Iterations* in that case.

Iterations  
Number of times to repeat the operation.

## Split Non-Planar Faces

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Split Non-Planar Faces`

</div>

Splits any selected faces that are bent beyond a given limit.

Max Angle  
Faces that are bent by more than this angle will be split.

<div class="hint">

<div class="title">

Hint

</div>

You can use bpy.ops.mesh.edge_rotate if you'd rather have certain newly created edges point in a different direction.

</div>

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="../../../../images/modeling_meshes_editing_mesh_cleanup_split-non-planar-before.png" alt="/images/modeling_meshes_editing_mesh_cleanup_split-non-planar-before.png" />
<figcaption>Original mesh.</figcaption>
</figure></td>
<td><figure>
<img src="../../../../images/modeling_meshes_editing_mesh_cleanup_split-non-planar-after.png" alt="/images/modeling_meshes_editing_mesh_cleanup_split-non-planar-after.png" />
<figcaption>Result of Split Non-Planar Faces.</figcaption>
</figure></td>
</tr>
</tbody>
</table>

## Split Concave Faces

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Split Concave Faces`

</div>

Splits any selected `concave <Concave Face>` faces so that only convex ones remain.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="../../../../images/modeling_meshes_editing_mesh_cleanup_split-concave-before.png" alt="/images/modeling_meshes_editing_mesh_cleanup_split-concave-before.png" />
<figcaption>Original mesh.</figcaption>
</figure></td>
<td><figure>
<img src="../../../../images/modeling_meshes_editing_mesh_cleanup_split-concave-after.png" alt="/images/modeling_meshes_editing_mesh_cleanup_split-concave-after.png" />
<figcaption>Result of Split Concave Faces.</figcaption>
</figure></td>
</tr>
</tbody>
</table>

## Merge by Distance

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Merge by Distance`

</div>

Merges the selected vertices that are closer to each other than a certain distance.

Merge Distance  
Vertices closer than this distance will be merged.

Unselected  
Allow merging selected vertices with unselected ones.

Sharp Edges  
If the mesh uses smooth shading and has custom split normals, this option will add edge marks where needed so that sharp edges will remain sharp after merging.

<div class="seealso">

The bpy.types.WeldModifier performs this operation non-destructively.

</div>

## Fill Holes

<div class="reference">

Mode  
Edit Mode

Menu  
`Mesh > Clean up > Fill Holes`

</div>

Fills each hole in the selected geometry with a face.

Sides  
The maximum number of sides: if a hole has more edges than this number, it will not be filled. Set to 0 to fill all holes.

<div class="seealso">

For filling a large hole that has many edges, Face Fill or grid_fill may be a better option.

</div>
