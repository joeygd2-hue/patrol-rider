---
tags: [external-vault, digest, modelling, texturing, baking]
source: https://wiki.polycount.com/wiki/Polycount
license: CC BY-SA 3.0
created: 2026-12-22
---
# Digest: Polycount Wiki

Our summary of [[23 - External Vaults/Polycount Wiki/SOURCE|Polycount Wiki]] (CC BY-SA 3.0, 73 pages, 235 images copied). The wiki was written by working game artists; it is the classic reference for normal maps, baking and modular environments. Each item names the page it comes from. *PATROLRIDER* lines say where it applies (mainly the Blender car and building pipeline in [[22 - Blender to Roblox Mesh Pipeline and LOD]] and [[11 - PBR SurfaceAppearance Workflow]]).

## Baking normal maps that do not break

1. **Every hard edge must also be a UV split** when you bake tangent-space normal maps (hard edge = split vertex normals = different smoothing group). Otherwise you get seams and gradients. [[23 - External Vaults/Polycount Wiki/Normal map|Normal map]]. *PATROLRIDER:* car body panels, wheel arches, window frames.
2. **Triangulate the low-poly before mirroring and before baking**, and export the same triangulation to the engine; a different triangulation in the engine than at bake time causes shading errors. [[23 - External Vaults/Polycount Wiki/Texture Baking|Texture Baking]].
3. **Explode the parts for the bake**: separate non-welded pieces by the same distance in the high-poly and the low-poly so rays do not hit neighbouring parts; reverse it afterwards. [[23 - External Vaults/Polycount Wiki/Texture Baking|Texture Baking]].
4. **Use a cage**: an inflated copy of the low-poly that fully encloses the high-poly controls the ray distance and removes most bake errors. [[23 - External Vaults/Polycount Wiki/Texture Baking|Texture Baking]]; Blender's matching settings are in [[Digest - Blender Manual]].
5. **Flat normal colour is (128,128,255), not 127**: with mirrored UVs, 127 shows a visible seam. [[23 - External Vaults/Polycount Wiki/Normal map|Normal map]].
6. **Know which normal-map convention the engine expects** and the compression artefacts it adds. [[23 - External Vaults/Polycount Wiki/Normal Map Technical Details|Normal Map Technical Details]], [[23 - External Vaults/Polycount Wiki/Normal Map Compression|Normal Map Compression]]. Roblox SurfaceAppearance expects OpenGL-style (+Y) maps (see [[11 - PBR SurfaceAppearance Workflow]]).

## Shading without textures

7. **Face weighted normals**: add small bevels and point vertex normals straight out of large flat faces; hard-surface objects then shade cleanly with no normal map at all. Cost: bevels create long thin triangles, which render slowly, so bevel only where the camera sees it. [[23 - External Vaults/Polycount Wiki/Face weighted normals|Face weighted normals]]. *PATROLRIDER:* the cheapest way to make box cars and barriers look manufactured; Blender's Weighted Normal modifier does it (see [[Digest - Blender Manual]]).
8. **Smoothing groups / hard edges decide the silhouette highlights**; read [[23 - External Vaults/Polycount Wiki/Smoothing Groups|Smoothing Groups]] and [[23 - External Vaults/Polycount Wiki/VertexNormal|VertexNormal]] before modelling the police cars.

## Cost of a mesh

9. **Count vertices, not only triangles.** GPUs see triangles and vertices; vertex count matters more, and every UV seam, smoothing split or material change duplicates the vertices along it. [[23 - External Vaults/Polycount Wiki/Polygon Count|Polygon Count]]. *PATROLRIDER:* fewer UV islands and one material per mesh on street props.
10. **LOD quality is decided mostly by the UV layout.** A veteran's advice quoted on the page: build and UV the low LOD first, then follow that layout for the high one, so geometry can be torn out without breaking UVs. Swapping LODs by player speed is a valid metric, because fast-moving objects hide detail loss. [[23 - External Vaults/Polycount Wiki/LevelOfDetail|LevelOfDetail]]. *PATROLRIDER:* traffic cars passing at speed can use lower LODs earlier.
11. **Overdraw**: every layer of transparency (particles, foliage cards) redraws the same pixels and costs fill rate. [[23 - External Vaults/Polycount Wiki/Overdraw|Overdraw]]. Keep rain and smoke particles small and few on phones.

## Textures

12. **Edge padding by texture size**: 256 = 2 px, 512 = 4 px, 1024 = 8 px, 2048 = 16 px; gutters between UV shells 2x the padding; best is to flood-fill all empty space. Otherwise mip-maps bleed colours into shells at distance. [[23 - External Vaults/Polycount Wiki/Edge padding|Edge padding]].
13. **Mip-maps and filtering**: distant textures shimmer without mip-maps; understand trilinear vs anisotropic filtering before blaming the texture. [[23 - External Vaults/Polycount Wiki/Mip Mapping|Mip Mapping]], [[23 - External Vaults/Polycount Wiki/Texture filtering|Texture filtering]]. Road markings seen at grazing angles suffer most.
14. **Tiling textures need even value**: the "Lab colour" technique removes light/dark blotches from a photo while keeping hue variation, so repetition stops being visible. [[23 - External Vaults/Polycount Wiki/Value correction|Value correction]], [[23 - External Vaults/Polycount Wiki/Tiling|Tiling]]. *PATROLRIDER:* asphalt and concrete MaterialVariants.
15. **PBR maps explained per channel**: [[23 - External Vaults/Polycount Wiki/PBR|PBR]], [[23 - External Vaults/Polycount Wiki/Albedo map|Albedo map]] (no lighting in albedo), [[23 - External Vaults/Polycount Wiki/Roughness map|Roughness map]], [[23 - External Vaults/Polycount Wiki/Metallic map|Metallic map]]. Pair with the measured values in [[Digest - Physically Based]].
16. **Texture atlases and decals** let many props share one material (one draw call family): [[23 - External Vaults/Polycount Wiki/Texture atlas|Texture atlas]], [[23 - External Vaults/Polycount Wiki/Decal|Decal]].

## Environments

17. **Modular pieces snap to a unit grid** and are reused many times for variety. [[23 - External Vaults/Polycount Wiki/Units|Units]], [[23 - External Vaults/Polycount Wiki/Modular environments|Modular environments]] (hub with the Jacob Norris modular building breakdown and links to the Gears of War and Tor Frick modular texture threads in [[23 - External Vaults/Polycount Wiki/Environment Modeling|Environment Modeling]] and [[23 - External Vaults/Polycount Wiki/Environment Texturing|Environment Texturing]]). *PATROLRIDER:* building kit in `src/shared/World/Build/Kit.luau`.
18. **Fog** blends distant objects to one colour; it hides streaming edges and gives depth. [[23 - External Vaults/Polycount Wiki/Fog|Fog]], [[23 - External Vaults/Polycount Wiki/Lighting|Lighting]], [[23 - External Vaults/Polycount Wiki/Bloom|Bloom]].
19. **Reference before modelling**: [[23 - External Vaults/Polycount Wiki/Vehicle Reference|Vehicle Reference]] (blueprint sites), [[23 - External Vaults/Polycount Wiki/Prop Reference|Prop Reference]]. Model original vehicles (no real brands), per our conventions.
