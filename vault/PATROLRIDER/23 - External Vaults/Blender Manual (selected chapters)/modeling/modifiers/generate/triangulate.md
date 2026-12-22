---
source: https://docs.blender.org/manual/en/latest/modeling/modifiers/generate/triangulate.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

<div class="index">

Modeling Modifiers; Triangulate Modifier

</div>

# Triangulate Modifier

The *Triangulate* modifier converts all faces in a mesh (quads and n-gons) to triangular faces. It fulfills the exact same function as the Triangulate tool in Edit Mode.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="../../../images/modeling_modifiers_generate_triangulate_before.png" width="320" alt="/images/modeling_modifiers_generate_triangulate_before.png" />
<figcaption>Mesh before Triangulate modifier.</figcaption>
</figure></td>
<td><figure>
<img src="../../../images/modeling_modifiers_generate_triangulate_after.png" width="320" alt="/images/modeling_modifiers_generate_triangulate_after.png" />
<figcaption>Mesh after Triangulate modifier.</figcaption>
</figure></td>
</tr>
</tbody>
</table>

## Options

<figure>
<img src="../../../images/modeling_modifiers_generate_triangulate_panel.png" class="align-right" width="300" alt="/images/modeling_modifiers_generate_triangulate_panel.png" />
<figcaption>The Triangulate modifier.</figcaption>
</figure>

Quad Method  
Beauty  
Split the quads in nice triangles, slower method.

Fixed  
Split the quads on their 1st and 3rd vertices.

Fixed Alternate  
Split the quads on their 2nd and 4th vertices.

Shortest Diagonal  
Split the quads along their shortest diagonal.

Longest Diagonal  
Split the quads along their longest diagonal. This is the preferred mode for cloth simulations.

N-gon Method  
Beauty  
Arrange the new triangles nicely, slower method.

Clip  
Splits n-gons using an ear-clipping algorithm (the same method of tessellation used for viewport display).

Minimum Vertices  
Minimum number of vertices a face must have to be triangulated. For example, setting this value to 5, will prevent triangulation of `Quads <Quad>` and only triangulate `N-gons <N-gon>`.
