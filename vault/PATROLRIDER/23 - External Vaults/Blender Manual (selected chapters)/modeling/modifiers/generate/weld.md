---
source: https://docs.blender.org/manual/en/latest/modeling/modifiers/generate/weld.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

<div class="index">

Modeling Modifiers; Weld Modifier

</div>

# Weld Modifier

The *Weld* modifier looks for groups of vertices within a threshold and merges them, collapsing the surrounding geometry.

## Options

<figure>
<img src="../../../images/modeling_modifiers_generate_weld_panel_connected.png" class="align-center" width="300" alt="/images/modeling_modifiers_generate_weld_panel_connected.png" />
<figcaption>The Weld modifier.</figcaption>
</figure>

Mode  
Method for choosing which vertices are merged.

All  
Merge includes all geometry including loose parts.

Connected  
Merge only includes attached geometry i.e. the modifier will not merge loose parts together.

Distance  
Maximum distance that the vertices must have each other to be merged.

Only Loose Edges `Connected Mode`  
Only collapse short edges which are not adjacent to any face. This is useful for example to stitch the seams used in cloth simulations.

Vertex Group  
When the *Vertex Group* option is selected, only vertices with weight above zero will be affected by the modifier.

`arrow_leftright` Invert  
Inverts the influence of the selected vertex group, meaning that the group now represents vertices that will not be merged by the modifier.

The setting reverses the weight values of the group.
