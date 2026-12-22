---
tags: [external-vault, digest, performance, networking, ui, roblox]
source: https://github.com/zawarudoovaheaven/roblox-dev-vault
license: CC BY 4.0
created: 2026-12-22
---
# Digest: Roblox Dev Vault (zawarudoovaheaven)

Our summary of [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/SOURCE|Roblox Dev Vault]] (CC BY 4.0, 211 notes). Compact, well-linked engine notes; mostly qualitative (it often says "check current docs" instead of giving numbers, which is honest). Best used as a checklist for performance, networking and UI engineering. AI-assisted community notes: verify API names in `research/05-roblox-platform-docs.md`.

## Rendering on phones

1. **Content must look acceptable at low graphics quality**, because many players run Automatic quality; post-processing (Bloom, DepthOfField, SunRays, ColorCorrection) costs every frame, so offer a quality toggle. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/Rendering_and_Mobile_Performance|Rendering and Mobile Performance]]. *PATROLRIDER:* a graphics setting in `SettingsRows.luau` that drops SunRays/DoF and secondary lights.
2. **Turn off `CastShadow` on small or hidden parts; avoid many dynamic lights; overlapping transparent parts, particles and UI layers cost fill rate** (same note). Thermal test: five minutes on an old phone.
3. **Instancing**: identical MeshParts (same MeshId, texture/SurfaceAppearance, material) draw together; per-part colour does not break this, unique textures do. Merging everything into huge unique unions *defeats* instancing, culling and streaming. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/Instancing_and_Draw_Calls|Instancing and Draw Calls]]. *PATROLRIDER:* building kits of repeated meshes, tinted by `Color`.
4. **LOD tools**: `RenderFidelity` (Automatic / Precise / Performance), `Model.LevelOfDetail` (StreamingMesh shows merged low-detail far models under streaming), custom distance swaps that also disable particles, lights and BillboardGuis beyond a radius, impostors for forests. Do not run LOD checks over thousands of objects every frame. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/Level_of_Detail|Level of Detail]].
5. **Streaming**: `ModelStreamingMode` Atomic/Persistent/PersistentPerPlayer; `RequestStreamAroundAsync` before teleports; client raycasts only see streamed parts, so authoritative checks stay on the server; streaming pop-in is a UX problem to test on phones. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/StreamingEnabled|StreamingEnabled]].

## Frame budget and profiling

6. **Spread work across frames**: time-sliced queues with a per-frame deadline, round-robin updates (1/k of entities per frame), low-importance updates at 4 to 10 Hz, distance tiers, and at least one item per frame so queues never starve. Heartbeat for simulation, PreRender for camera-tied visuals. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/Frame_Budgeting|Frame Budgeting]]. *PATROLRIDER:* traffic AI, street-light fading and minimap refresh.
7. **MicroProfiler**: pause (Ctrl+P) to read a frame; wide Physics lane = physics problem, wide script lanes = Luau, long render submit = draw calls; wrap our code in balanced `debug.profilebegin`/`profileend` labels behind a debug flag. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/MicroProfiler|MicroProfiler]].
8. **Physics cost**: anchor everything that does not move; `CanQuery`/`CanTouch`/`CanCollide` off on decoration; Box or Hull collision fidelity for props; debris and loose parts cause spikes, clean them up on a timer. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/07_PERFORMANCE_OPTIMIZATION_&_PROFILING/Physics_Performance|Physics Performance]]. *PATROLRIDER:* every street prop anchored with CanQuery off unless we raycast it.

## Networking and authority

9. **Bandwidth arithmetic**: bytes x messages per second x recipients; a 100-byte message at 20 Hz to 50 players is 100 KB/s of server upload. Send less often, only to relevant players, changes only; cosmetic traffic over `UnreliableRemoteEvent`. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/03_NETWORKING_SECURITY_&_BUFFERS/Network_Bandwidth_Budget|Network Bandwidth Budget]]. *PATROLRIDER:* pursuit HUD updates and siren state.
10. **Network ownership** is per assembly, set once at spawn (switching causes a hitch); anything client-owned can be teleported or flung by an exploiter, so important outcomes stay server-validated. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/02_ENGINE_&_DATAMODEL/Network_Ownership|Network Ownership]]. Matches our driver-owns-car plus `MotionValidator.luau` design.
11. **Movement sanity checks**: sample position on the server every 0.5 to 1 s, compare horizontal speed with the allowed maximum times a tolerance (1.3x to 2x plus slack, tuned from logs), keep an "allowed teleport" token for our own teleports, reset to the last good position before ever kicking. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/03_NETWORKING_SECURITY_&_BUFFERS/Movement_Sanity_Checks|Movement Sanity Checks]].

## UI engineering

12. **HUD hierarchy and data flow**: urgent information biggest and highest contrast, periodic info (score, timers) quieter, rare info in menus; update on change, not every frame, except continuous values; timers from server timestamps; HUD values display-only (server decides). [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/04_UI_UX_&_COMPONENT_DRIVEN/Custom_HUD_Design|Custom HUD Design]]. Minimap: a ViewportFrame camera is simple but costly; icon-based radar maths is cheaper. *PATROLRIDER:* `HudController.luau`, `MinimapGeometry.luau`.
13. **Responsive UI**: `ScreenInsets` for notches and Roblox buttons, `UIAspectRatioConstraint` for art, `UIScale` for global scale, `UISizeConstraint` for min/max; touch targets about 44 to 48 px; primary actions in the lower corners, centre clear; switch prompts on `LastInputTypeChanged`; gamepad focus with `GuiService.SelectedObject`. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/04_UI_UX_&_COMPONENT_DRIVEN/Responsive_and_Mobile_UI|Responsive and Mobile UI]].
14. **Springs over tweens for interactive UI** (retarget keeps velocity); animate `UIScale`, `Position`, transparency, not `Size` inside layouts; stop springs when settled; reduced-motion option; cap simultaneous animations on phones. [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/04_UI_UX_&_COMPONENT_DRIVEN/UI_Animation_and_Springs|UI Animation and Springs]].

Map of content: [[23 - External Vaults/Roblox Dev Vault (zawarudoovaheaven)/00_MOC/MOC_Performance|MOC Performance]] and the other `00_MOC` notes.
