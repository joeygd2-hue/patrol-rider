---
source: https://docs.blender.org/manual/en/latest/sculpt_paint/texture_paint/tool_settings/options.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

# Options<span id="bpy.types.ImagePaint.use_occlude"></span><span id="bpy.types.ImagePaint.dither"></span>

Bleed  
Seam Bleed extends the paint beyond UV island bounds to avoid visual artifacts (like bleed for baking).

Dither  
Amount of dithering when painting on 8-bit images.

Occlude  
With Geometry occlusion active only exposed (not hidden by other mesh parts) pixels are affected. This also allows for 3D stencils to be used to mask out areas of the surface too.

Backface Culling  
With backface culling enabled you can only paint on the front side of faces.

<div class="seealso">

See the Brush Display options.

</div>

## External<span id="bpy.types.ImagePaint.screen_grab_size"></span>

Screen Grab Size  
Size of the captured image for reprojecting.

Quick Edit  
Edit a snapshot of the viewport in an external image editor.

Apply  
Project edited image back onto the object.

Apply Camera Image  
Project an edited render from the active camera back onto the object.
