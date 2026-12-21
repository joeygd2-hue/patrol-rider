# Sources — verbatim copies of openly licensed documents

Every file in this folder is an **unmodified copy** of a page from Roblox's official Creator Documentation
repository, with one attribution header added at the top of the file.

| | |
|---|---|
| Origin | https://github.com/Roblox/creator-docs |
| Commit | `ee698cc691486d4f20a726559c1bcf5b1940e3ef` (committed 2026-12-19, cloned 2026-12-21, `git clone --depth 1`) |
| Licence (prose) | Creative Commons Attribution 4.0 International — repository file `LICENSE`; README §Licenses: "For prose, this project uses the Creative Commons Attribution 4.0 International Public License." |
| Licence (code samples) | MIT — repository file `LICENSE-CODE`, "Copyright (c) 2023 Roblox Corporation" |
| Attribution | © Roblox Corporation, Roblox Creator Documentation, CC BY 4.0 |
| Changes | None to the bodies. Header comment added. Images were **not** copied (they are referenced by relative paths such as `../assets/...` that resolve inside the repository or on https://create.roblox.com/docs/). `.yaml` API reference pages were renamed to `.yaml.md` so Obsidian lists them. |

Nothing from DevForum, blogs, videos, or commercial guides is copied here: those are summarised in our own
words in `../Notes/` with links. Third-party repositories catalogued in `../Repositories and Assets.md`
were inspected but not copied.

The pages are MDX: tags such as `<Alert>`, `<Tabs>`, `<GridContainer>` are layout components of the docs
site, and `Class.X.Y|Y` is the docs' cross-reference syntax for the engine member `X.Y`.

## Why these pages

- **Lighting** — the authoritative description of every `Lighting`, `Atmosphere`, `Sky`, `Clouds`,
  post-effect and local-light property, plus Roblox's own outdoor/indoor lighting tutorials with values.
- **VFX** — particle, beam and trail references (rain, spray, exhaust, light shafts, siren glow).
- **Materials** — `MaterialService`/`MaterialVariant`, PBR maps, texture budgets, decals/textures, neon signs.
- **Meshes** — mesh specs, export requirements, Blender plugin, glTF, solid modelling (`GeometryService`),
  procedural models, terrain.
- **EnvironmentArt** and **Showcases** — Roblox's environment-art curriculum and the art write-ups of
  *Beyond the Dark* and *The Mystery of Duvall Drive* (trim sheets, wet `MaterialVariant`s, modular grids,
  packages, texture budgets).
- **Performance** — draw calls, instancing, shadows, transparency overdraw, streaming, SLIM.
- **UI** — Roblox's UI-design curriculum and HUD meter tutorial.
- **Pipeline** — Open Cloud asset upload guide and the `EditableImage` / `EditableMesh` reference pages
  (permissions toggle, memory budgets, 1024² and 60k-vertex/20k-triangle limits).

## File list

| Folder | File | Original path in `content/en-us/` |
|---|---|---|
| EnvironmentArt | [tutorials_curriculums_environmental-art_assemble-an-asset-library.md](EnvironmentArt/tutorials_curriculums_environmental-art_assemble-an-asset-library.md) | `tutorials/curriculums/environmental-art/assemble-an-asset-library.md` |
| EnvironmentArt | [tutorials_curriculums_environmental-art_develop-polished-assets.md](EnvironmentArt/tutorials_curriculums_environmental-art_develop-polished-assets.md) | `tutorials/curriculums/environmental-art/develop-polished-assets.md` |
| EnvironmentArt | [tutorials_curriculums_environmental-art_optimize-your-experience.md](EnvironmentArt/tutorials_curriculums_environmental-art_optimize-your-experience.md) | `tutorials/curriculums/environmental-art/optimize-your-experience.md` |
| EnvironmentArt | [tutorials_use-case-tutorials_modeling_assemble-modular-environments.md](EnvironmentArt/tutorials_use-case-tutorials_modeling_assemble-modular-environments.md) | `tutorials/use-case-tutorials/modeling/assemble-modular-environments.md` |
| Lighting | [effects_light-sources.md](Lighting/effects_light-sources.md) | `effects/light-sources.md` |
| Lighting | [environment_atmosphere.md](Lighting/environment_atmosphere.md) | `environment/atmosphere.md` |
| Lighting | [environment_clouds.md](Lighting/environment_clouds.md) | `environment/clouds.md` |
| Lighting | [environment_global-wind.md](Lighting/environment_global-wind.md) | `environment/global-wind.md` |
| Lighting | [environment_lighting.md](Lighting/environment_lighting.md) | `environment/lighting.md` |
| Lighting | [environment_post-processing-effects.md](Lighting/environment_post-processing-effects.md) | `environment/post-processing-effects.md` |
| Lighting | [environment_skybox.md](Lighting/environment_skybox.md) | `environment/skybox.md` |
| Lighting | [tutorials_curriculums_core_building_customize-global-lighting.md](Lighting/tutorials_curriculums_core_building_customize-global-lighting.md) | `tutorials/curriculums/core/building/customize-global-lighting.md` |
| Lighting | [tutorials_use-case-tutorials_lighting_enhance-indoor-environments.md](Lighting/tutorials_use-case-tutorials_lighting_enhance-indoor-environments.md) | `tutorials/use-case-tutorials/lighting/enhance-indoor-environments.md` |
| Lighting | [tutorials_use-case-tutorials_lighting_enhance-outdoor-environments.md](Lighting/tutorials_use-case-tutorials_lighting_enhance-outdoor-environments.md) | `tutorials/use-case-tutorials/lighting/enhance-outdoor-environments.md` |
| Lighting | [tutorials_use-case-tutorials_lighting_light-with-props.md](Lighting/tutorials_use-case-tutorials_lighting_light-with-props.md) | `tutorials/use-case-tutorials/lighting/light-with-props.md` |
| Materials | [art_modeling_material-reference.md](Materials/art_modeling_material-reference.md) | `art/modeling/material-reference.md` |
| Materials | [art_modeling_surface-appearance.md](Materials/art_modeling_surface-appearance.md) | `art/modeling/surface-appearance.md` |
| Materials | [art_modeling_texture-specifications.md](Materials/art_modeling_texture-specifications.md) | `art/modeling/texture-specifications.md` |
| Materials | [parts_materials.md](Materials/parts_materials.md) | `parts/materials.md` |
| Materials | [parts_textures-decals.md](Materials/parts_textures-decals.md) | `parts/textures-decals.md` |
| Materials | [tutorials_use-case-tutorials_modeling_create-neon-signs.md](Materials/tutorials_use-case-tutorials_modeling_create-neon-signs.md) | `tutorials/use-case-tutorials/modeling/create-neon-signs.md` |
| Meshes | [art_blender.md](Meshes/art_blender.md) | `art/blender.md` |
| Meshes | [art_modeling_assign-textures.md](Meshes/art_modeling_assign-textures.md) | `art/modeling/assign-textures.md` |
| Meshes | [art_modeling_export-requirements.md](Meshes/art_modeling_export-requirements.md) | `art/modeling/export-requirements.md` |
| Meshes | [art_modeling_gltf-export.md](Meshes/art_modeling_gltf-export.md) | `art/modeling/gltf-export.md` |
| Meshes | [art_modeling_roblox-blender-plugin.md](Meshes/art_modeling_roblox-blender-plugin.md) | `art/modeling/roblox-blender-plugin.md` |
| Meshes | [art_modeling_specifications.md](Meshes/art_modeling_specifications.md) | `art/modeling/specifications.md` |
| Meshes | [parts_meshes.md](Meshes/parts_meshes.md) | `parts/meshes.md` |
| Meshes | [parts_procedural-models.md](Meshes/parts_procedural-models.md) | `parts/procedural-models.md` |
| Meshes | [parts_solid-modeling.md](Meshes/parts_solid-modeling.md) | `parts/solid-modeling.md` |
| Meshes | [parts_terrain.md](Meshes/parts_terrain.md) | `parts/terrain.md` |
| Performance | [performance-optimization_design.md](Performance/performance-optimization_design.md) | `performance-optimization/design.md` |
| Performance | [performance-optimization_improve.md](Performance/performance-optimization_improve.md) | `performance-optimization/improve.md` |
| Performance | [performance-optimization_scene-analysis.md](Performance/performance-optimization_scene-analysis.md) | `performance-optimization/scene-analysis.md` |
| Performance | [performance-optimization_test-on-hardware.md](Performance/performance-optimization_test-on-hardware.md) | `performance-optimization/test-on-hardware.md` |
| Performance | [workspace_streaming_index.md](Performance/workspace_streaming_index.md) | `workspace/streaming/index.md` |
| Performance | [workspace_streaming_slim.md](Performance/workspace_streaming_slim.md) | `workspace/streaming/slim.md` |
| Performance | [workspace_streaming_techniques.md](Performance/workspace_streaming_techniques.md) | `workspace/streaming/techniques.md` |
| Pipeline | [cloud_guides_usage-assets.md](Pipeline/cloud_guides_usage-assets.md) | `cloud/guides/usage-assets.md` |
| Pipeline | [reference_engine_classes_EditableImage.yaml.md](Pipeline/reference_engine_classes_EditableImage.yaml.md) | `reference/engine/classes/EditableImage.yaml` |
| Pipeline | [reference_engine_classes_EditableMesh.yaml.md](Pipeline/reference_engine_classes_EditableMesh.yaml.md) | `reference/engine/classes/EditableMesh.yaml` |
| Showcases | [resources_beyond-the-dark_building-architecture.md](Showcases/resources_beyond-the-dark_building-architecture.md) | `resources/beyond-the-dark/building-architecture.md` |
| Showcases | [resources_the-mystery-of-duvall-drive_develop-a-moving-world.md](Showcases/resources_the-mystery-of-duvall-drive_develop-a-moving-world.md) | `resources/the-mystery-of-duvall-drive/develop-a-moving-world.md` |
| Showcases | [resources_the-mystery-of-duvall-drive_materialize-the-world.md](Showcases/resources_the-mystery-of-duvall-drive_materialize-the-world.md) | `resources/the-mystery-of-duvall-drive/materialize-the-world.md` |
| Showcases | [resources_the-mystery-of-duvall-drive_stream-in-immersion.md](Showcases/resources_the-mystery-of-duvall-drive_stream-in-immersion.md) | `resources/the-mystery-of-duvall-drive/stream-in-immersion.md` |
| UI | [tutorials_curriculums_user-interface-design_choose-an-art-style.md](UI/tutorials_curriculums_user-interface-design_choose-an-art-style.md) | `tutorials/curriculums/user-interface-design/choose-an-art-style.md` |
| UI | [tutorials_curriculums_user-interface-design_implement-designs-in-studio.md](UI/tutorials_curriculums_user-interface-design_implement-designs-in-studio.md) | `tutorials/curriculums/user-interface-design/implement-designs-in-studio.md` |
| UI | [tutorials_curriculums_user-interface-design_wireframe-your-layouts.md](UI/tutorials_curriculums_user-interface-design_wireframe-your-layouts.md) | `tutorials/curriculums/user-interface-design/wireframe-your-layouts.md` |
| UI | [tutorials_use-case-tutorials_ui_create-hud-meters.md](UI/tutorials_use-case-tutorials_ui_create-hud-meters.md) | `tutorials/use-case-tutorials/ui/create-hud-meters.md` |
| UI | [ui_appearance-modifiers.md](UI/ui_appearance-modifiers.md) | `ui/appearance-modifiers.md` |
| VFX | [effects_beams.md](VFX/effects_beams.md) | `effects/beams.md` |
| VFX | [effects_particle-emitters.md](VFX/effects_particle-emitters.md) | `effects/particle-emitters.md` |
| VFX | [effects_trails.md](VFX/effects_trails.md) | `effects/trails.md` |
| VFX | [tutorials_use-case-tutorials_vfx_custom-particle-effects.md](VFX/tutorials_use-case-tutorials_vfx_custom-particle-effects.md) | `tutorials/use-case-tutorials/vfx/custom-particle-effects.md` |
