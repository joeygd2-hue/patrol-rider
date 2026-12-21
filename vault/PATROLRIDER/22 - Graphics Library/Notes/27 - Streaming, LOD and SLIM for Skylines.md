---
tags: [graphics, streaming, lod, slim, skyline]
source-types: [official-docs, own-analysis]
licence: own words; official facts from Roblox Creator Docs (CC BY 4.0)
---
# 27 — Streaming, LOD and SLIM for skylines

> **Takeaway:** With `StreamingEnabled`, anything beyond the stream radius disappears unless it is
> `Persistent` or has a model LOD. **SLIM** (`Model.LevelOfDetail = SLIM`) renders composite low-detail
> stand-ins for streamed-out models and cuts draw calls — but it only works for models that **exist at
> edit time** in a place **saved to Roblox with Team Create**. PATROLRIDER builds its world at runtime,
> so today SLIM does nothing for us. Options: a small hand-made `Persistent` skyline now; later **bake
> the generated city into the place file** so SLIM can transcode it. Also enable **frustum streaming**
> (`Player.FrustumStreaming = Automatic`) — it is designed for high-speed driving.

## Sources

- Roblox Creator Docs: *SLIM* (prerequisites: streaming on, place saved to Roblox, Team Create enabled;
  supported: anchored static models of Parts/MeshParts/Decals/SpecialMeshes/PartOperations; excluded:
  models modified at runtime, **models generated at runtime**, animated/physics models, Humanoids,
  ParticleEmitters; prefer grouping many nearby models under one SLIM model, avoid thousands of SLIM
  objects or far-apart groupings; generation takes 1–2 min, cached on the CDN), *Instance streaming*
  (model streaming modes; Persistent models sent before `PersistentLoaded`, never streamed out, "for very
  rare circumstances"), *Frustum streaming* (`Player.FrustumStreaming`: `Default`/`Disabled`/
  `Automatic`/`Enabled`; Automatic triggers on narrow FOV, **high velocity looking along the movement
  direction**, or camera far from the focus; server-only property; increases memory/CPU), *Improve
  performance* (SLIM to reduce LOD draw calls) — `../Sources/Performance/` (CC BY 4.0).
- API verified in type defs: `Model.LevelOfDetail: Enum.ModelLevelOfDetail` (`Automatic`, `Disabled`,
  `SLIM`, `StreamingMesh`), `Model.ModelStreamingMode` (`Atomic`, `Default`, `Nonatomic`, `Persistent`,
  `PersistentPerPlayer`), `Player.FrustumStreaming`, `Workspace.PredictiveStreamingMode`
  (`Default` currently = Disabled, `Enabled`), `Workspace.StreamingTargetRadius`.

## Current settings (default.project.json)

`StreamingEnabled true`, `StreamingMinRadius 512`, `StreamingTargetRadius 3072`,
`StreamingIntegrityMode PauseOutsideLoadedArea`, `ModelStreamingBehavior Improved`. At 320 studs/s the
player crosses 3,072 studs in ~9.6 s — streaming must keep up (world.md checklist item 2).

## Recommendations

1. **Frustum streaming, now (code-only):**
   ```lua
   -- server, on PlayerAdded
   player.FrustumStreaming = Enum.FrustumStreamingMode.Automatic
   ```
   Streams what is ahead of a fast car beyond the radius — exactly the highway case. Watch memory on phones.
2. **Predictive streaming:** `Workspace.PredictiveStreamingMode = Enabled` in the project file (prepares
   content along likely paths); test with and without.
3. **Persistent skyline (code-only):** one `Model` "Skyline" with ≤ 300 parts (simplified tallest towers,
   bridge arches, crane silhouettes, distant hills cards), `ModelStreamingMode = Persistent` set by a
   server Script before parenting. It gives the horizon at all times; Atmosphere blends it.
4. **Bake the city (track B, needs Studio):** run the world generator at edit time (Studio command bar,
   a plugin, or a `ProceduralModel` generator — `ProceduralModel` exists in type defs, see
   `../Sources/Meshes/parts_procedural-models.md`), save the result into the place (or as `.rbxm` under
   `assets/`), then mark **district-sized groups** (e.g. one per 1024-stud chunk of buildings — the
   Kit's chunk models are already the right granularity) `LevelOfDetail = SLIM`. Publish with Team
   Create on. Runtime builder then only builds what must stay dynamic (signals, lamps' light objects).
   Trade-off: place file size (research/05 §16.2: legacy publish endpoint lists a 10 MB limit) vs. boot
   time and SLIM.
5. **Don't SLIM:** traffic lights (runtime state), anything with ParticleEmitters, lamps whose material
   switches at night (runtime modification excludes SLIM — keep lamp heads in a separate non-SLIM model).

## Common mistakes

- Expecting `LevelOfDetail = SLIM` on runtime-built models to work (docs: excluded).
- Thousands of tiny SLIM models (docs: hurts performance).
- Persistent mode on large content (memory; docs: very rare use).
- `WaitForChild` without timeout on streamed content (research/05 §17 item 34).

## Apply to PATROLRIDER

- [ ] `src/server/Main.server.luau` or a player service: `player.FrustumStreaming =
  Enum.FrustumStreamingMode.Automatic` on join.
- [ ] `default.project.json`: try `"PredictiveStreamingMode": "Enabled"` (explicit enum form if the
  pinned Rojo doesn't know it — research/05 §16.1).
- [ ] `src/server/Services/WorldService.luau`: build `Skyline` (Persistent) first in `Start`.
- [ ] Track B decision (owner + lead): bake static city into the place to unlock SLIM.
