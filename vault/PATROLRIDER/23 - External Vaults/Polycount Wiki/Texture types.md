---
source: https://wiki.polycount.com/wiki/Texture_types
revision: 6387
revision_date: 2015-05-24T17:49:39Z
license: CC BY-SA 3.0 (https://creativecommons.org/licenses/by-sa/3.0/)
authors: Polycount wiki contributors (page history: https://wiki.polycount.com/wiki/Texture_types?action=history)
changes: converted from MediaWiki markup to Markdown with pandoc; templates dropped; images downscaled
---

# Texture types

These are some of the map types used when [texturing](Texturing.md) game models. In all cases, the different map types work together to produce the final image rendered onscreen. Artists create these maps in tandem to ensure the contribution from each work in balance. In most cases, these images can be considered masks for material attributes that work on a per-pixel level, instead of a single-value slider, such as transparency or gloss.

The most common types are [diffuse](https://wiki.polycount.com/wiki/DiffuseMap), [emissive](https://wiki.polycount.com/wiki/Emissive_map), [normal](Normal%20map.md), [opacity](https://wiki.polycount.com/wiki/Transparency_map), [specular](Specular%20color%20map.md), and [gloss](https://wiki.polycount.com/wiki/Specular_gloss_map). Which types you use will be dictated by the asset itself, and the Art Direction for the project. Depending on the needs of a game, multiple types may be [packed](https://wiki.polycount.com/wiki/ChannelPacking) into a single [file](Texture%20formats.md).

In a [Physically-based rendering](PBR.md) scheme, the common types are [albedo](Albedo%20map.md), [microsurface](https://wiki.polycount.com/wiki/Microsurface_map), [reflectivity](https://wiki.polycount.com/wiki/Reflectivity_map), and [normal](Normal%20map.md) maps.

- [Brief Considerations About Materials](http://www.manufato.com/?p=902) by [Pedro Toldeo](http://www.manufato.com/?page_id=2) is an explanation of various map types, especially specular maps.
- [Texturing for Dummies](http://www.leighvanderbyl.com/pdf/texturing.pdf) by [Leigh van der Byl](http://www.leighvanderbyl.com/about-me/) is a PDF overview of texturing and texture types. ([alternative download site](http://www.3dlinks.com/downloads/texturing.pdf))

## Color Maps

The most common type is diffuse, the colors seen on the model. This map varies in appearance the most, due to art direction or technical requirements of a given asset.

- [Diffuse maps](https://wiki.polycount.com/wiki/Diffuse_map) are used to create the albedo, the diffuse reflection of light from a surface.
- [Albedo maps](Albedo%20map.md) are a more specialized form of diffuse used in [PBR](PBR.md) shaders, and represent only the base colors of a surface.
- [Detail maps](https://wiki.polycount.com/wiki/Detail_map) are tiled detail textures that are blended in when geometry is viewed up close.
- Gradient maps and Color look-up tables can be used to modify colors of a scene or model by mapping one color to another in a 1d or 2d fashion. These are typically global assets, not specific to any model.
- Masking for color variation, player customizable assets, or material regions can be considered color maps.

## Transparency Maps

- [Transparency maps](https://wiki.polycount.com/wiki/Transparency_map), also known as opacity, are used to cut out parts of a surface, usually for alpha blending. For example: fire, grass, hair, smoke, water, windows, etc.

## Bump Maps

- [Bump maps](https://wiki.polycount.com/wiki/Bump_map) are 2d grayscale maps that modify shading of geometry, typically used for fine detail of a surface.
- [Normal maps](Normal%20map.md) are 3D bump maps that modify [Vertex normals](https://wiki.polycount.com/wiki/Vertex_normal) to give the appearance of higher detailed geometry.
- [Radiosity normal maps](https://wiki.polycount.com/wiki/Radiosity_normal_map) are a specialized blending of light maps and normal maps.
- [Displacement maps](https://wiki.polycount.com/wiki/Displacement_map) are similar to bump but store height information and modify geometry when rendered, modifying both appearance of shading and silhouette.
- [Height maps](https://wiki.polycount.com/wiki/Height_map) are typically used to deform terrain meshes moving vertices up and down.
- [Vector displacement maps](https://wiki.polycount.com/wiki/Vector_displacement_map) are an extension of height, but can transform vertices in any axis.
- Wrinkle maps vary in implementation, but store localized bump values for wrinkles on clothing when characters bend in certain ways.

\- The following aren't necessarily bump types, but work to a similar effect.

- [Parallax maps](https://wiki.polycount.com/wiki/Parallax_map) "slide" other textures along a surface simulating height and depth in geometry.
- [DuDv maps](https://wiki.polycount.com/wiki/DuDv_map) modify UVs of a mesh to distort the other textures on a per-pixel basis.
- [Flow maps](https://wiki.polycount.com/wiki/Flow_map) are similar to DuDv, defining direction-based distortion, such as water flow or anisotropic highlighting.
- [Curvature maps](https://wiki.polycount.com/wiki/Curvature_map) are notable for use during production, storing convexity/concavity in greyscale.

## Specular Maps

- [Specular maps](Specular%20color%20map.md) control how reflective the surface is, and can adjust the shape of the reflection. Specular usually simulates only the reflections of the brightest light sources in a scene. Specular maps can also be used to control how much [environment maps](Environment%20map.md) will appear on a surface.
- [Gloss maps](https://wiki.polycount.com/wiki/Specular_gloss_map) control how wide or narrow the specular highlight appears.
- [Roughness maps](Roughness%20map.md) are Gloss maps in a [PBR](PBR.md) system, representing how smooth or rough a surface is. Also called Microsurface.
- Reflectivity is Specular in a [PBR](PBR.md) system, representing how much light is reflected off a surface.
- [Metallic maps](Metallic%20map.md) are an alternate to Reflectivity in [PBR](PBR.md), they differ by marking materials as metallic or non-metallic. In this method, the Albedo map works like regular with non-metals, but it acts as reflectivity for metal areas. Also called Metalness.
- [Anisotropic maps](https://wiki.polycount.com/wiki/Anisotropic_map) govern the shape of the specular highlights from real-time lights, often used for hair shading.
- [Brdf maps](https://wiki.polycount.com/wiki/Brdf_map) govern reflection by mapping camera angles to light values.
- Fresnel / Rim light maps are used to control how much light appears on extreme angles of a surface, such as velvet or small fine hair.

## Environment Maps

[Environment maps](Environment%20map.md) are typically used for reflective surfaces, showing the scene around the model, what is being reflected. This is a cheap hack to avoid rendering an accurate view of the actual scene, which is typically too slow to render in real time.

- [Cube maps](https://wiki.polycount.com/wiki/Cube_map) are the most common type, which features six faces of a panorama mapped to a cube.
- [Diffusely convolved cube map](https://wiki.polycount.com/wiki/Diffusely_convolved_cube_map) is a blurred cube map that better represents the ambient light than an accurate reflection.
- [Spherical environment map](https://wiki.polycount.com/wiki/Spherical_environment_map) AKA Litsphere or MatCap is a simple, single-image reflection, mapping light and color values to angles of a hemisphere.

## Light Maps

- [Light maps](Light%20map.md) store complex pre-computed lighting for surfaces in a scene.
- [Ambient occlusion maps](Ambient%20occlusion%20map.md) are pre-computed calculations of ambient light bounce on a surface.
- Cavity maps are narrower version of ambient occlusion, keeping dark shadows to crevices and sharp corners only.
- [Emissive map](https://wiki.polycount.com/wiki/Emissive_map) (aka Glow or Self-illumination) mimic surfaces that emit light, like a computer monitor, a vehicle dashboard at night, or magical effects.
- [Radiosity normal maps](https://wiki.polycount.com/wiki/Radiosity_normal_map) are a specialized blending of light maps and normal maps.
- Thickness maps are a measurement of how thick/thin a surface is. Typically used for faking light passing through a surface when lit from behind, such as a cat's ear or a stretched hide.

## Other Maps

- [Texture Coordinates](Texture%20Coordinates.md) AKA UV maps refer to the unwrapped shape of a model, used in production as a wireframe template when working in a 2d image editor during texturing.
- SSS / Subsurface Scattering maps fake the behavior of light bounce inside of a semitranslucent surface, such as skin or wax.
- Subdermal maps are used in skin shaders, representing the layer underneath skin: fatty tissue, blood tone and blood vessels.

[Category:Texturing](https://wiki.polycount.com/wiki/Category%3ATexturing) [Category:TextureTechnique](https://wiki.polycount.com/wiki/Category%3ATextureTechnique) [Category:Tutorials](https://wiki.polycount.com/wiki/Category%3ATutorials) [Category:Glossary](https://wiki.polycount.com/wiki/Category%3AGlossary)
