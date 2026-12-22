---
tags: [external-vault, digest, blender, roblox, pipeline, local-only]
source: https://github.com/romangigliotti123-arch/vault-notes-01
license: none stated (source not committed; this digest is our own summary)
created: 2026-12-22
---
# Digest: Roblox Dev Mastery Vault, Blender-for-Roblox research (local-only source)

Our own-words summary of the Blender-for-Roblox part of the *rbx-dev-vault* by Roman (GitHub romangigliotti123-arch). The repository has **no licence**, so the text stays in the git-ignored `research/vaults/roblox-dev-mastery-vault/` and is not committed; see [[Local-only - Roblox Dev Mastery Vault]]. Main files: `Roblox/blender/blender-topic-blender-roblox-export-import.md`, `blender-topic-mesh-texture-limits.md`, `blender-playbook.md` (plus a `sources/` note per claim).

The vault is AI-compiled, but it labels every claim **OFFICIAL / CORROBORATED / SINGLE-SOURCE / OUTDATED-UNSURE** and links a source note. We keep those labels. Anything dated 2026 may have changed again; re-check in Studio and against `research/05-roblox-platform-docs.md` before relying on it. Pairs with [[22 - Blender to Roblox Mesh Pipeline and LOD]] and [[Digest - Blender Manual]].

## Import and scale

1. **Importer unit change (OFFICIAL, single source):** from 2026-06-16, non-stud units (m, cm, mm, ft, in) convert at 25:7 studs per metre (about 3.57) instead of 20; the old ratio made metre-authored meshes about 5.6x too large. A Scale Factor field multiplies on top; 5.6 restores the old behaviour. The Stud unit is unchanged and is the default. *PATROLRIDER:* decide once whether Blender files are authored in studs or metres, write the choice and the importer setting in `docs/LOCAL_SESSION.md`, and check one known-size test cube after every Studio update.
2. **Reimport (OFFICIAL, beta since 2025-11-13)** updates imported Models and SurfaceAppearances in place (right-click or Alt+Shift+R) and **matches meshes by name**: renaming a mesh in Blender creates a new MeshPart. Keep object names stable across iterations.
3. **Quick Import** (Alt+M) imports one file with default settings, without animations and without adding to inventory (OFFICIAL).
4. **The importer sets DoubleSided and Transparency automatically** when the colour map is wired to alpha in the Blender material and exported as glTF/FBX (OFFICIAL).

## Export from Blender

5. **FBX export settings (OFFICIAL):** Apply Scalings = FBX Unit Scale, Path Mode = Copy with Embed Textures, Add Leaf Bones off, selected objects only, no lights or cameras.
6. **Apply modifiers before export (CORROBORATED):** an unapplied Geometry Nodes result exported as the base mesh only (their example: 2,688 triangles came out as 2). Do not move pivots or rename meshes if you plan to Reimport.
7. **glTF carries textures, not node trees (OUTDATED/UNSURE):** bake procedural or box-projected shaders to the asset's UVs and pack images, or they render black; one report says only 3 of 7 PolyHaven maps survived (AO and displacement dropped).
8. **Official Roblox Blender plugin (OFFICIAL):** v1.0.5 (2026-04-20) fixes install on Blender 5.0/5.1, needs Blender 3.2+, may not work on 4.x; one-time "Install Dependencies" click; read the system console for errors.
9. **Headless batch runs**: `blender --background --factory-startup --python-exit-code 1 --python script.py`, then check the exit code and that the output file exists (OFFICIAL; without the flag Blender exits 0 even when the script fails). Useful for the local session's asset scripts.

## Limits that shape the models

10. **20,000 triangles per mesh** (OFFICIAL, several sources); the importer auto-simplifies above that. Quads count as two triangles. *PATROLRIDER:* a police car body can be several meshes (body, glass, wheels, lightbar) each under the cap.
11. **One material per mesh, one UV set, UVs inside 0 to 1** for validation (OFFICIAL; UV check has no auto-fix). Multi-material cars become several MeshParts.
12. **Texture sizes (OFFICIAL):** engine supports up to 4096 x 4096; devices under 3.5 GB RAM stay at 1k; guidance 256 px for a 5 x 5 stud surface, 512 for 10 x 10, 1024 for 20 x 20; PBR about 256 per 2 x 2 x 2 studs, 1024 max at 8 x 8 x 8.
13. **SurfaceAppearance formats (OFFICIAL):** colour and normal 24-bit RGB; roughness, metalness and emissive mask 8-bit grayscale; normal maps OpenGL tangent space (flat 127,127,255); metalness workflow only; albedo with no baked lighting. SurfaceAppearance overrides `TextureID` and takes precedence over MaterialVariant; its maps generally cannot be changed by scripts at runtime.
14. **AlphaMode** Opaque / Overlay (default) / Transparency / TintMask; with Transparency, `MeshPart.Transparency` 0 suits hard cutouts (foliage, fences) and at least 0.02 suits soft gradients (OFFICIAL).
15. **Mesh Streaming** (`Workspace.MeshStreamingAndImprovedLoDs`, opt-in at the time of writing) streams per-mesh LODs under a memory budget and ignores RenderFidelity while enabled (OFFICIAL, check current status). *PATROLRIDER:* relevant for skylines; see [[27 - Streaming, LOD and SLIM for Skylines]].
16. **Changing mesh content creates a new Mesh ID**; even moving a mesh in Blender changes floats and misses the upload cache (OFFICIAL). Freeze transforms before the final export to avoid churn.

Other parts of the vault (not digested here): about 215 topic playbooks and 120 game case studies under `Roblox/`, of mixed quality.
