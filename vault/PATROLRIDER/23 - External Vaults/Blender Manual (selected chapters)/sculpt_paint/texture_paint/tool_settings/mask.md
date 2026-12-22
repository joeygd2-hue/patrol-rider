---
source: https://docs.blender.org/manual/en/latest/sculpt_paint/texture_paint/tool_settings/mask.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

# Mask

<figure>
<img src="../../../images/sculpt-paint_texture-paint_tool-settings_mask_panel.png" class="align-right" alt="/images/sculpt-paint_texture-paint_tool-settings_mask_panel.png" />
<figcaption>Mask settings.</figcaption>
</figure>

## Stencil Mask

Specify an additional image texture that defines masked surfaces. Masked surfaces can be defined with the Mask brush and will not be affected by painting.

The mask can be deactivated by the checkbox in the header.

Stencil Image  
Image used as a mask. See ui data block.

UV Layer  
Allows you to select the UV layer for the mask image.

Display Color  
Mask color in the viewport. See ui color picker.

`image_alpha` Invert  
Inverts the mask.

## Cavity Mask

Cavity masking means that the brush will be masked if there is a cavity or a hill on the mesh surface depending on the mesh options. The cavity algorithm is vertex-based.
