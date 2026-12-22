---
source: https://docs.blender.org/manual/en/latest/modeling/meshes/uv/tools/rip.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

# Rip Region

<div class="reference">

Tool  
`Toolbar > Rip Region`

</div>

The *Rip Region* tool interactively separates selected UV elements (vertices, edges, or faces) from connected components, creating a "rip" in the UV map. After the separation, the selection can be moved in the direction of the mouse pointer, allowing the detached elements to be repositioned interactively.

This is useful for isolating UV islands or unwrapping overlapping elements without affecting surrounding geometry.

<table>
<tbody>
<tr class="odd">
<td><figure>
<img src="../../../../images/modeling_meshes_uv_tools_rip_before.png" alt="/images/modeling_meshes_uv_tools_rip_before.png" />
<figcaption>Before.</figcaption>
</figure></td>
<td><figure>
<img src="../../../../images/modeling_meshes_uv_tools_rip_after.png" alt="/images/modeling_meshes_uv_tools_rip_after.png" />
<figcaption>After.</figcaption>
</figure></td>
</tr>
</tbody>
</table>

<div class="note">

<div class="title">

Note

</div>

The *Rip Region* tool is not compatible with bpy.types.ToolSettings.use_uv_select_sync. To use this tool, make sure Sync Selection is disabled in the UV Editor.

</div>

<div class="seealso">

- Rip Move UV Operator -- operator version of the rip operator.
- Mesh editing Rip -- Similar functionality for mesh editing in the 3D Viewport.

</div>
