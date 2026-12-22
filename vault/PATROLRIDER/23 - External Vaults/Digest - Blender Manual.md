---
tags: [external-vault, digest, blender, modelling, baking, uv]
source: https://docs.blender.org/manual/en/latest/
license: CC BY-SA 4.0
created: 2026-12-22
---
# Digest: Blender Manual (selected chapters)

Our summary of the official manual chapters in [[23 - External Vaults/Blender Manual (selected chapters)/SOURCE|Blender Manual (selected chapters)]] (CC BY-SA 4.0). The manual says what each button does; Polycount says why ([[Digest - Polycount Wiki]]); Roblox-specific import rules are in [[Digest - Roblox Dev Mastery Vault (Blender for Roblox)]] and [[22 - Blender to Roblox Mesh Pipeline and LOD]]. Links point to the copied chapter.

## Hard-surface shading (cars, barriers, lamp posts)

1. **Weighted Normal modifier** = face weighted normals in one click. Weighting modes Face Area, Corner Angle, or both multiplied; **Weight 50 = all faces uniform**, above 50 favours big faces (what we want for car panels); Threshold rounds near-equal weights; Keep Sharp respects sharp edges; Face Influence uses face strength set by the Bevel tool/modifier. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/normals/weighted_normal|Weighted Normal Modifier]].
2. **Bevel modifier with Limit Method = Angle** bevels only the sharp edges; **Harden Normals** points the normals of the bevelled faces to keep large faces flat-shaded. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/generate/bevel|Bevel Modifier]], interactive tool: [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/editing/edge/bevel|Bevel Edges]].
3. **Smooth by Angle** (a bundled geometry-nodes modifier, added by Shade Auto Smooth) sets edges sharp by the angle between faces, which gives the hard/soft edge splits. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/normals/smooth_by_angle|Smooth by Angle]], normals editing tools in [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/editing/mesh/normals|Normals]].
4. **Mirror modifier with clipping/merge** for symmetric car bodies; apply it before UV packing if the two sides need unique texture. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/generate/mirror|Mirror Modifier]]. **Array** for repeated railings, fence posts and window rows: [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/generate/array|Array Modifier]].
5. **Clean the mesh before export**: Merge by Distance, Delete Loose, Degenerate Dissolve, Limited Dissolve. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/editing/mesh/cleanup|Clean Up]].

## Triangle budget

6. **Decimate modifier**: Collapse (Ratio, Symmetry, Triangulate options), Un-Subdivide and Planar modes; Delimit keeps UV seams and sharp edges intact. Use it to make LOD meshes for Roblox. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/generate/decimate|Decimate Modifier]].
7. **Triangulate modifier** (Quad Method Beauty, Keep Normals) to freeze the triangulation used for the bake, so the engine shades like the baker did (Polycount rule). [[23 - External Vaults/Blender Manual (selected chapters)/modeling/modifiers/generate/triangulate|Triangulate Modifier]].
8. **Retopology tools** (automatic remesh, or manual: snapping new vertices to the original mesh and the Poly Build tool) when a sculpt or kitbash must become a game mesh. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/retopology|Retopology]].

## UVs

9. **Mark seams on hard edges, then Unwrap**; Seams from Islands recovers seams from an existing layout. [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/uv/editing|UV Editing]] (sections Unwrap, Mark/Clear Seams, Seams from Islands), [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/uv/unwrapping/seams|Seams]].
10. **Average Island Scale, then Pack Islands with a Margin** gives even texel density and padding between shells (Polycount padding: 4 px at 512, 8 px at 1024). [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/uv/editing|UV Editing]] (sections Pack Islands, Average Island Scale), layout advice: [[23 - External Vaults/Blender Manual (selected chapters)/modeling/meshes/uv/workflows/layout|Layout Workflow]].

## Baking (Cycles)

11. **Selected to Active**: rays go from the low-poly (active) inwards to the high-poly (selected). Use **Cage** with **Cage Extrusion**, or a custom **Cage Object** with identical topology; without a cage, **Max Ray Distance** limits the rays. [[23 - External Vaults/Blender Manual (selected chapters)/render/cycles/baking|Render Baking]].
12. **Normal bakes in Tangent space** (the default) are correct for game meshes. **Margin** in pixels with type **Extend** or **Adjacent Faces** creates edge padding automatically (same page).
13. **Bevel shader node** fakes rounded edges at render/bake time; bake it into the normal map to get smooth highlights on a low-poly with no extra geometry. [[23 - External Vaults/Blender Manual (selected chapters)/render/shader_nodes/input/bevel|Bevel Node]].
14. **Principled BSDF** inputs map to Roblox SurfaceAppearance: Base Color → ColorMap, Metallic → MetalnessMap, Roughness → RoughnessMap, Normal → NormalMap, Emission for lamps. [[23 - External Vaults/Blender Manual (selected chapters)/render/shader_nodes/shader/principled|Principled BSDF]].

## Export

15. **glTF 2.0 add-on**: textures must be PNG or JPEG; normal maps are tangent-space **+Y up (OpenGL style, same as Roblox)**; glTF packs occlusion in R, roughness in G, metallic in B of one image (ORM). Roblox SurfaceAppearance wants separate grayscale roughness and metalness maps, so split the channels before upload. [[23 - External Vaults/Blender Manual (selected chapters)/addons/scene_gltf2|glTF 2.0]].
16. **FBX** chapter (mainly import options) and **Unit Scale** in the scene properties: the unit scale only changes displayed values, not internal behaviour. Match Roblox's importer unit setting (see the Roblox digest for the 2026 change). [[23 - External Vaults/Blender Manual (selected chapters)/files/import_export/fbx|FBX]], [[23 - External Vaults/Blender Manual (selected chapters)/scene_layout/scene/properties|Scene Properties]].
17. **Texture painting** in Blender for quick dirt, decals and mask maps without other software. [[23 - External Vaults/Blender Manual (selected chapters)/sculpt_paint/texture_paint/introduction|Texture Paint Introduction]].

*PATROLRIDER:* these apply to the local session's Blender work (`docs/LOCAL_SESSION.md`): police and civilian car bodies (`src/shared/Vehicle/Parts/MeshBody.luau` expects uploaded meshes), building kits and street furniture.
