---
source: https://docs.blender.org/manual/en/latest/render/shader_nodes/input/bevel.html
source_commit: de59faa1dc83f7b4b77b15526fe9d88d8716df5e
license: CC BY-SA 4.0 (https://creativecommons.org/licenses/by-sa/4.0/), Blender Documentation Team
changes: converted from reStructuredText to Markdown with pandoc; Sphinx roles simplified; images downscaled
---

# Bevel Node

`Cycles Only`

<figure>
<img src="../../../images/node-types_ShaderNodeBevel.webp" class="align-right" alt="/images/node-types_ShaderNodeBevel.webp" />
</figure>

The Bevel shader node can be used for rendering rounded corners. Like bump mapping, this does not modify the actual geometry, only the shading is affected. Slight rounding on edges helps to capture specular highlights that you would also see in the real world.

Note that this is a very expensive shader, and may slow down renders by 20% even if there is a lot of other complexity in the scene. For that reason, we suggest to mainly use this for baking or still frame renders where render time is not as much of an issue. The bevel is a faster option when it works, but sometimes fails on complex or messy geometry.

<div class="note">

<div class="title">

Note

</div>

**The Bevel node will not produce a valid result when:**

- The object is either a Caustic caster  
  or Caustic receiver while the scene contains an active Caustic caster, Caustic receiver, and Shadow Caustic Light.

- index is active while using the OptiX rendering backend.

</div>

## Inputs

Radius  
Width of the bevel effect on edges.

Normal  
Normal to apply bevel on top of, to be combined with a bump for example. When not connected, uses the surface normal.

## Properties

Samples  
Number of samples to take for each shader evaluation. More samples give more accurate results, but are also slower to render. The default value of 4 works well for most cases, with any noise resolved by using more AA samples.

## Outputs

Normal  
Standard normal output.

## Examples

<figure>
<img src="../../../images/render_shader-nodes_input_bevel_example_setup.png" alt="/images/render_shader-nodes_input_bevel_example_setup.png" />
<figcaption>A minimal node setup for working with the Bevel node.</figcaption>
</figure>

<figure>
<img src="../../../images/render_shader-nodes_input_bevel_example.jpg" alt="/images/render_shader-nodes_input_bevel_example.jpg" />
<figcaption>Bevel shader bringing out specular highlights on the edges.</figcaption>
</figure>
