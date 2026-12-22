---
tags: [reference, roblox, vfx, scripting]
created: 2026-11-14
updated: 2026-11-14
---
# Roblox Move Script Recipes
> [!info] What this is
> The skill scripts from a community pack, taken apart into reusable recipes with their exact numbers. All are **client-only showcases** (no server hit, no damage); a real move needs the server-decides-hits pattern from [[Roblox VFX Script Patterns]]. Related: [[Roblox VFX Emitter Conventions]] · Persona Move Selector

## 1. Mystic Slash (MysticSlashOs, `ReplicatedStorage.Szl.MythicSlash.Client`)
A 5-beat combo on a test ball (F key). All numbers sit in one `SETTINGS` table at the top: a good habit to copy.
| Beat | What happens | Numbers |
|---|---|---|
| 1. Two side slashes | Emit attachments `AttachmentLeftHorizontal1/2`, wait, then `Right…1/2` | `SLASH_DELAY` 0.47 s between |
| 2. Rise | Eased lerp up and forward at −45° | 12 studs up, 20 forward, `LERP_SPEED` 0.1 per frame, EaseInOutCubic |
| 3. Vertical slashes | Emit 6 named `…Vertical…` attachments, pause | `UPTILT_DELAY` 0.2 s |
| 4. Slam | Clone `Downslam` effect, accelerate down at 70° until a ground ray hits | `SLAM_ACCELERATION` 1000 studs/s², ray 100 studs |
| 5. Impact | Clone `GroundEffect`, **impact frame**, camera shake, pause | CC Contrast −50, Saturation −1 for 0.23 s; shake 12 / 6 / 0.1 / 0.5; `POST_SLAM_DELAY` 0.26 s |
| 6. Dash + big slash | Eased lerp 55 studs forward, `DashSlash` emit, then `AttachmentBigSlashHorizontal1/2` | `DASH_LERP_SPEED` 0.08 per frame, `POST_DASH_DELAY` 0.2 s; cooldown 3 s; effects cleaned after 2 s |

- **Named-attachment trick:** each slash is just an Attachment full of emitters, placed and rotated on the character. The script fires them by name (`EmitNamedEffect(parent, {names})`), so the artist can re-aim slashes without touching code.
- **Bug to avoid:** the lerps add a fixed 0.1 / 0.08 per Heartbeat, so a 144 FPS player finishes 2.4× faster than a 60 FPS one. Use `alpha += dt / duration`.

## 2. Aimed arrow (MysticSlashOs, `Szl.Arrow.Client`)
- F spawns the arrow 5 studs above the root; it **turns to follow the mouse every RenderStepped** until launch.
- On spawn: each Beam starts at width 0 and tweens to its saved Width0/Width1 over 1.3 s (Cubic Out); emitters are disabled, then after 0.3 s they `Emit(EmitCount)` and switch on.
- Launch: linear TweenService move at **500 studs/s** (duration = distance / 500), max 300 studs.
- Hit: only checked **when the tween ends** (one raycast), then `ArrowThingyExplosion` emits each emitter after its own `EmitDelay`, non-emitter parts fade to transparency 1 over 0.3 s after 1.4 s. Shake 3 / 6 / 0.1 / 0.5.
- **Bug:** `TIME_BEFORE_LAUNCH = math.random(1.8, 2.3)` → `math.random` truncates to integers, so it is always 1 or 2 s. Use `Random.new():NextNumber(1.8, 2.3)`.

## 3. booderman529 skill modules (day2 Golden Vow / Flame Grant, day3 Dragonwound, day4 Light Thrust)
Layout: `ReplicatedStorage.Assets[<skill name>]` holds the anim, sounds and effect parts; `ClientSkills.<Skill>` is a ModuleScript that **returns `function(plr)`**. Each module does its own VFX. Needs the original author's place and two missing modules (`KILOFUNCTIONS` with EmitDescendants/DisableDescendants/weld, `BoatTween` for NumberSequence tweens), so they do not run as-is. They are **R15** (LowerTorso, RightHand).
- **Pose hold:** play the anim, `AdjustSpeed(0)` to freeze on the charge pose, wait (Golden Vow: 1.15 s), then `AdjustSpeed(1)` and set `TimePosition` (0.833) to jump to the release. Light Thrust slows to 0.65 for 0.417/0.65 s, then skips to `TimePosition 2.283` when the thrust ends.
- **Two-step impact flash (Light Thrust):** at +0.035 s add a Highlight (fill transparent, outline white, `DepthMode Occluded`) and a ColorCorrection (Brightness 1, Contrast 5, Saturation −1, Tint #74D5FF). After 0.0625 s flip it: Brightness 0, Contrast −5, Tint white, outline black. After another 0.0625 s remove both. Two frames, bright then inverted, reads as a manga impact.
- **Thrust with physics:** a BodyPosition first lifts 7 studs (P 1500, D 300), then retargets 45 studs forward / 6 down with P tweened 20→1000 over 0.5 s (Quad In) so it accelerates, then a short hop 14 forward / 4.5 up (P 700), and is removed after 1 s. A spinning trail part follows `UpperTorso` each Heartbeat; its trail attachments tween inward to (0,0,−2) over 0.95 s so the trail tightens. Landing sound on `Humanoid.StateChanged → Landed`. (BodyPosition is deprecated: use AlignPosition.)
- **Camera shake without drift:** CameraShaker at `RenderPriority.Last` saves the clean CFrame; a `BindToRenderStep("ShakeReset", First)` restores it before the next frame. Shake per skill: `ShakeOnce(2.85, 25, 0, 0.45)`.
- Effects clean themselves with `Debris:AddItem` (3–5 s); PointLights fade with short Quad tweens (0.1–0.375 s).

## 4. Pirate gun Tool (oldpirate)
1. On Activate: clone `PirateVFX.LoadVFX` into the root, play `shoot` (Action priority).
2. +0.45 s: Wind shake preset; 6 trail parts orbit the root at radius 6–8 for 35–95 frames each (random direction), every emitter in the root fires.
3. +1.3 s more: muzzle emitters fire; a `Bullet` part tweens **Size → 67×13.8×16 in 0.15 s** while moving 25 studs, then **flattens to 47.75×0×0 in 0.25 s**: a stretch-and-vanish beam. Root recoils 3 studs. ColorCorrection set to 0.1 / −5 / −1 (impact frame) and restored after 0.15 s. Earthquake shake.
4. Two rock lines (dark grey, 4–7 studs) are spawned every 3 studs for 60 studs on both sides, then shrink to 0 with Back In after 0.5 s; a ground-break decal fades.
- The author's `GetMarkerReachedSignal("Load"/"Shoot")` version is commented out as "LITERALLY BROKEN": markers only fire if the animation is published and owned, so they fell back to `task.delay`. Same lesson as [[Roblox File and Studio Tricks]] (Studio-only anims).

## 5. Generic EmitAll with windows (BlueSlashesOS `Model.Script`)
For each descendant: wait its `EmitDelay`, then **ParticleEmitter** → `Enabled = true` for `EmitDuration` and `Emit(EmitCount)`; **Beam/Trail** → enabled for `EmitDuration`; **Sound** → play after its `Delay` attribute. Repeat every `VFXDuration` (15 s). This is the most complete emit loop in the pack; the beam-width version is in the arrow above.

## 6. Small patterns
- **Looping beam pulse** (`Szl.Beam.Client`): tween Width0/Width1 0→2 over 1.5 s, Cubic InOut, repeat −1, reverses = breathing beam.
- **Spin parts** (Venti Burst, fire aura): `CFrame *= CFrame.Angles(0, 0.03–0.05, 0)` each frame on an invisible part that carries emitters. Cheap swirl; better on the client with dt.
- **MeshLoader** (MysticSlashOs `ReplicatedFirst.MeshCreator_MeshLoaderActor`): rebuilds an EditableMesh from zlib-compressed JSON vertex/triangle attributes on a `MeshSaveFile` Configuration (yields every 100 verts). Needs EditableMesh enabled; not needed for normal VFX.
