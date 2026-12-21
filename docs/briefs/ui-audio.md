# Brief — UI, HUD and runtime audio engineer

The interface must feel like a professional driving game and never hide the road; audio carries half the
feeling. Follow `docs/briefs/README.md`.

**Read:** ARCHITECTURE (all; §5–§6 are the controller APIs you consume), GAME_DESIGN §8–§9,
`vault/PATROLRIDER/22 - Graphics Library/Notes/24 - Driving HUD Visual Design.md`, `25 - Colour Script
and Palette.md`, `28 - Camera, FOV and Speed Feel.md`, `research/01-reference-games.md` §B.1–B.3 (what the
references' HUDs and garages show — Night Rider's live stat deltas + cart, Patrol Sim's
`DISPATCH: … / YOU: Copy, en route.` transcript), `research/02-gta-police-mods.md` §4.1 (radar head
layout), §4.3 (radio UI states), §4.8 (MDT-lite), `research/05` §9 (Audio API: `AudioPlayer` + `Wire`,
`AudioEmitter`, `AudioTextToSpeech`), §10.3, §10.6–10.7, §11, §17 F.

**You own:** `src/client/UI/*` (UI kit: theme, components, layout helpers), `src/client/Controllers/`
`HudController`, `MenuController`, `GarageUiController`, `RadarUiController`, `DispatchUiController`,
`PursuitUiController`, `MinimapController`, `NotificationController`, `SettingsUiController`,
`TouchControlsController`, `AudioController`, `VehicleAudioController`, `RadioController`, `tests/specs/ui/*`,
`tests/harness/ext/ui.luau`, `docs/reports/ui.md`.

Gameplay controllers (`VehicleController`, `InputController`, `CameraController`, `DispatchController`,
`PursuitController`, `ProfileController`, `RadarController`, `TrafficController`) are other owners':
read their state and Signals, call their action functions; never edit them. `RadarController` and
`TrafficController` may still be stubs or missing on main when you start — code against ARCHITECTURE
§6.3–6.4 and guard with `if RadarController then`-style checks plus tests using fakes.

## Build order

1. **UI kit** (`UI/Theme`, `UI/Components`): one original visual language (dark translucent panels,
   one accent colour per state, a condensed sans for numbers — pick from the built-in font families
   listed in research/05 §11.3, e.g. a highway-sign style face for road names), spacing scale, rounded
   panels with `UIStroke`, icon glyphs made from shapes/text (no image uploads), tweened transitions that
   respect `GuiService.ReducedMotionEnabled`, `UIScale` driven by viewport size and a HUD-scale setting.
   Every ScreenGui sets `ResetOnSpawn = false`, `IgnoreGuiInset` / `ScreenInsets` deliberately.
2. **Driving HUD** (`HudController`): speed (mph/kph setting), gear, RPM arc with redline, boost/Focus
   bar, light stage + siren tone chips, unit status chip with timer, location cluster (road, cross street,
   heading, district, speed-limit sign from `RoadGraph:describe` / lane limit). Updates only when values
   change; ≤ 10 Hz for text; bottom-right cluster; nothing in the centre of the road view.
3. **Dispatch panel + radio** (`DispatchUiController`, `RadioController`): transcript of `Line`s with
   speaker tags, the 12-second offer card (accept/decline with key glyphs and touch buttons, countdown),
   active-incident card (type, vehicle, location, distance, phase), call list (MDT-lite tab). Radio
   audio: priority alert tone, squelch, a short static bed, and the line spoken with `AudioTextToSpeech`
   (`AutoLocalize = false`, string `VoiceId` per dispatcher personality, band-pass + light distortion
   chain) when the `subtitles`/voice settings allow; respect the TTS rate limit (cache, skip when budget
   is exhausted) and never voice player text.
4. **Pursuit HUD** (`PursuitUiController`): top-centre only during a pursuit — Resolve bar, gap/visual
   meter, level stars, `LOSING SUSPECT` warning, Arrest Progress ring and the standstill confirm prompt,
   gadget slots with cooldown rings, Precision combo toasts, the end-of-incident `RewardSummary` card
   (lines animating in, grade letter, rank-up flourish).
5. **Radar head** (`RadarUiController`): three windows TARGET / LOCK (or FAST) / PATROL per antenna with
   direction chevrons, antenna chip, `+N over limit` helper, lock indicator, day/night themes from the
   `radarTheme` setting, lock beep / tone through `AudioController`.
6. **Minimap** (`MinimapController`): rotating road map drawn from the plan's lanes (pre-render road
   segments into a `CanvasGroup`/frames once, then move/rotate; no per-frame instance creation), player
   arrow, suspect blip (solid / flashing / last-known ✕ with search ring), incident marker, route line from
   `DispatchController.getRoute()`, auto-zoom with speed.
7. **Notifications** (`NotificationController`): `Notify` toasts by kind, rank-up and achievement banners.
8. **Menus** (`MenuController`, `GarageUiController`, `SettingsUiController`): main menu over a slow
   cinematic camera (Patrol / Garage / Career / Settings), **garage** with a `ViewportFrame` preview of the
   vehicle built by `VehicleBuilder.build(def, loadout, { display = true })`, tier tabs, stat bars with
   live deltas, price/rank gate, buy/select through the garage remotes, customization slots with a cart
   and total (Night Rider pattern), plate text entry; **career file** (rank ladder with thresholds,
   stats, daily challenges with claim, achievements); **settings** (every `Types.Settings` key: audio
   buses, units, transmission, camera, radar, dispatcher voice, subtitles, reduced flashing, camera shake,
   steering assist, graphics low, HUD scale). The menu replaces `GameConfig.Debug.AutoDeploy`: add a
   `GameConfig.Debug.SkipMenu` flag (lead-owned file, minimal additive edit) defaulting to false and make
   "Patrol" deploy the active vehicle through `RequestDeploy`; keep AutoDeploy working when SkipMenu is true.
9. **Touch controls** (`TouchControlsController`): throttle/brake pedals, steering (slider or tilt-free
   left/right zones), handbrake, lights, siren, radar lock, respond/decline, gadgets, boost, camera —
   feeding `InputController.setTouchDrive` / `press`, laid out within safe insets, sized for thumbs,
   hidden when the preferred input is not touch. Gamepad: every menu navigable with `GuiService.SelectedObject`.
10. **Runtime audio** (`AudioController`, `VehicleAudioController`): buses master/engine/siren/radio/ambient/ui
    on the Audio API with user volumes from settings; ids from `Config/AudioManifest` via
    `AssetRegistry`, skipping ids that are 0 silently; engine = cross-faded RPM-band loops on an
    `AudioEmitter` per vehicle (local car 2D-ish, remote cars 3D) driven by DriveState / replicated speed;
    sirens from the `SirenTone` attribute with the air-horn duck; tyre squeal from slip; wind from speed.
    `AudioManifest` may not exist yet (the art engineer is creating it) — code against
    `{ [id]: { asset, bus, loop, baseVolume, refRpm? } }` and test with a fake manifest.
11. **Tests:** every controller builds its UI in the harness without errors for keyboard, gamepad and
    touch; HUD formatting (units, gear "R/N/1…", distance strings); offer countdown; reward card lines sum;
    garage purchase/apply flows against stubbed remotes (`env.onInvoke`); settings round-trip; minimap
    builds from the real plan within an instance budget; audio graph wiring (players → wires → outputs)
    and that zero ids create nothing. `docs/reports/ui.md`: screen inventory, instance counts, and an
    in-engine checklist for the local session (what to screenshot on PC, phone and gamepad).
