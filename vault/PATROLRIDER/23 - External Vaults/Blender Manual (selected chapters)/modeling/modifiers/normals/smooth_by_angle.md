---
source: https://docs.blender.org/manual/en/latest/modeling/modifiers/normals/smooth_by_angle.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

<div class="index">

Modeling Modifiers; Smooth By Angle Modifier

</div>

# Smooth By Angle Modifier

Sets the sharpness of mesh edges based on the angle between the neighboring faces.

<div class="note">

<div class="title">

Note

</div>

This is a geometry nodes asset that is included in the bundled "Essentials" asset library.

</div>

<div class="tip">

<div class="title">

Tip

</div>

This modifier can easily be added to an object with bpy.ops.object.shade_auto_smooth or removed with bpy.ops.object.shade_smooth or bpy.ops.object.shade_flat.

</div>

## Options

Angle  
Maximum angle between face normals that will be considered as smooth.

Ignore Sharpness  
Smooth all edges, even if they have been marked as Sharp.
