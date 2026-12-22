---
source: https://docs.blender.org/manual/en/latest/modeling/meshes/uv/uv_texture_spaces.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

# UVs & Texture Space

## UV Maps

<div class="reference">

Mode  
All Modes

Panel  
`Properties > Data > UV Maps`

</div>

If you have a mesh object selected, you'll find its UV maps in the Data tab of the Properties editor. After selecting a map, you can view and edit it in the UV editor.

One mesh can have multiple UV maps (e.g. one map per texture), although it's also possible to reuse a UV map for multiple textures.

<figure>
<img src="../../../images/modeling_meshes_uv_uv-texture-spaces_uv-maps.png" alt="/images/modeling_meshes_uv_uv-texture-spaces_uv-maps.png" />
<figcaption>The UV Maps panel in the Data tab.</figcaption>
</figure>

<div id="bpy.types.MeshUVLoopLayer.active_render">

`restrict_render_off`/`restrict_render_on` Active Render  
Marks the UV map as the default one for rendering. The *Active Render* UV map is used for:

- The UV Pass for compositing
- The texture_coordinate for material shading.
- The uv_map for material shading when no UV map is specified.

`add` Add UV Map  
Duplicates the selected UV map, or creates a new one if the list is empty.

`remove` Remove UV Map  
Removes the selected UV map.

</div>

## Texture Space

<div class="reference">

Mode  
All Modes

Panel  
`Properties > Data > Texture Space`

</div>

This panel lets you configure the object's `Texture Space`, which is a 3D box used for generating texture coordinates without the use of a UV map. You can visualize the texture space using the option in the display panel.

<div id="bpy.types.Mesh.texture_mesh">

Texture Mesh `Mesh objects`  
Use another mesh for texture indices. The vertices of the two objects must be perfectly aligned or the UV map will be distorted.

</div>

<div id="bpy.types.Mesh.use_auto_texspace">

Auto Texture Space  
Calculates the texture space automatically.

</div>

<div id="bpy.types.Mesh.texspace_location">

<div id="bpy.types.Mesh.texspace_size">

Location X, Y, Z, Size X, Y, Z  
Lets you define the texture space manually, relative to the object. Note that you can also edit it in the 3D Viewport -- see [Editing](#editing) below.

</div>

</div>

<div id="bpy.ops.curve.match_texture_space">

Match Texture Space `Curve objects`  
Modifies the *Location* and *Size* to match the object's bounding box. This disables Auto Texture Space.

</div>

### Editing

<div class="reference">

Mode  
Object Mode

Menu  
`Object > Transform > Move/Scale Texture Space`

</div>

Click one of these menu items, then move the mouse to adjust the texture space and press `LMB` to confirm. While transforming, you can use keyboard shortcuts to lock certain axes; see the status bar.

### Accessing

When setting up a material shader, you can use the *Generated* output of the texture_coordinate to read the 3D coordinate inside the object's texture space. You can then pass this coordinate to a texture node.

<div class="tip">

<div class="title">

Tip

</div>

Texture spaces do not have rotation support. You can use a mapping to manually rotate the coordinate in the material shader instead.

</div>
