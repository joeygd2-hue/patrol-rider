---
tags: [vfx, reference, ultimates]
date: 2026-11-01
---
# VFX Study: Ultimate References (8 clips)

Notation used below (the contact sheets themselves are not included in this public copy):
- `sheetN` covers a whole clip.
- `cNx` strips show every frame (30 fps) around a key moment.
- Frame numbers below are at 30 fps.

## The 8 clips

### 1. Purple storm vortex (21 s, plays twice)
- **Read:** sky / world-event ultimate.
- **0-2.2 s, anticipation:** a glowing rune disc appears in the sky. It is several concentric spinning rings with glyphs.
- **2.6-4.4 s, build:** a lavender cloud bank swells around the disc, and a stack of about 6 horizontal rings descends toward the ground.
- **4.9 s, climax:** a huge cloud swirl expands until it fills the screen. Then a light pillar connects the rings to the ground and pulses.
- **9.8 s:** a second flash.
- **10.2-11 s, outro:** collapses into a dark vortex "eye", shrinks to a hair-thin beam, and is gone.
- **Lessons:**
  - Anticipation, then climax flash, sustain, a second beat, and implode.
  - Ending on a thin beam reads as "power leaving", not just a fade.

### 2. Cinematic samurai iaido ultimate (9.7 s). A strong reference for sword ultimates.
- **f0-12:** close-up on the blade guard, red glint. Silhouette crouch. A smear slash crosses the frame.
- **f13-25:** the character is a pure black silhouette backlit by white-cyan light pillars. These are the impact frames.
- **f26-29:** white horizontal dash streak with a red ember.
- **2.4-4.4 s:** dash past the target, leaving white wind-smear slashes. Blue-white hit flash on the enemy.
- **Time-stop beat:** the whole grade shifts to cold blue, with streaky wind-slash lines frozen in the air. After that it returns to grey.
- **Sheathe:** close shot of the character kneeling. A blade "click", then 1-2 frames later blue lightning cracks burst along the ground. This is the "you were already cut" moment.
- **6.8 s:** close-up of the blade glowing cyan, then blue slash arcs explode on the enemy.
- **Lessons:**
  - The camera does half the work: close-up, wide, close-up.
  - Silhouette frames plus cold tint sell the speed.
  - The delayed damage after the sheathe is the payoff.

### 3. White-blue lightning storm (20 s, plays twice)
- **Read:** variant of clip 1 with lightning.
- Jittering lightning bolts crawl over a white cloud mass.
- **One fully black frame at 2.1 s, then a whiteout at 12.7 s.** These are classic impact frames.
- Mushroom shape: a column plus a cap. Ends in the vortex eye and thin beam like clip 1.
- **Lesson:** black frame, then white frame, then the effect. That gives the hit its "weight".

### 4. Purple burst slash on a checker floor (10.4 s, 2 casts)
- **Wind-up (f0-14):** a dust ring and ground swirl, with wisps of debris spiralling in.
- **f15:** the whole screen tints purple for about 2 frames, with a spiky starburst sprite.
- **f17-21:** jagged Z-shaped lightning slash lines, and a thin ring on the ground.
- **f29:** a giant white spiky starburst close to the camera, then another purple tint (f31-32) and spark particles.
- **Lesson:** a rhythm of tint flash, slash lines, a big sprite flash, then a second tint flash. Two beats feel stronger than one big one.

### 5. Black-white ink slash (6.7 s, plays twice)
- **Charge (f10-13):** a tiny white swirl orb on the character.
- **f14-17:** the whole character turns pure white, a glow silhouette.
- **f24-31:** huge two-tone manga crescents: black ink brush rings with white cores. Small red ember sparks and a dust puff.
- **Lesson:** a white body flash is a cheap, very readable "I'm charging" tell. Two-tone ink crescents look stylish and cost little.

### 6. Pink crystal-shard burst (11 s loop)
- Radial burst of long, stretched pink-white spikes with a hot core.
- Decays into white sparkle stars that drift and fade.
- **Lesson:** two emitters. The first is a fast spike burst aligned to velocity, with a short lifetime. The second is slow sparkles with drag and a slight float. Perfect for crits and the petal ultimate.

### 7. Gameplay-distance combat test (18.7 s)
- Dash hits on dummies from a wide camera. Each hit pops an orange fireball with a ring.
- **Lesson:** at real play distance, effects must be **bigger, brighter and higher-contrast** than they look in close-ups. Orange on a grey world reads well; subtle effects vanish.

### 8. Grey-white crystal ultimate with chromatic aberration (16.9 s, 3 casts)
- **Wind-up:** white thread ribbons spiral up around the character, like trails orbiting.
- **Climax:**
  - Whiteout with **rainbow chromatic fringes at the screen edges** (red left, cyan right).
  - Crystal shards explode outward, and a thin flat ground ring shockwave goes out.
  - **Halo rings stack vertically** above the character like a crown.
  - Heavy smoke at the base.
- **3rd cast, the biggest:**
  - A black dome frame (an inverted impact frame, f6-8).
  - Then white burst with **radial speed lines** (zoom blur), flying rock chunks, and a giant flat ring sweeping past the camera.
- **Lesson:** escalate across casts. The same toolkit (rings, shards, flashes) scaled up becomes the ultimate.

## Techniques that repeat, and how to do each in Roblox

| Technique | Seen in | Roblox build |
|---|---|---|
| Impact frames (1-3 black/white frames) | 2, 3, 8 | Full-screen Frame, plus `Highlight` (Fill black or white, DepthMode Occluded) on characters for the silhouette. VFXPlayer already has `ImpactFrame`. |
| Screen tint flash | 2, 4 | `ColorCorrectionEffect.TintColor` for 2 frames, then tween back over 0.2 s |
| Chromatic edge fringe | 8 | Two screen-edge ImageLabels with red and cyan gradients, additive-looking, for 3-4 frames |
| Radial speed lines and zoom | 2, 8 | UI overlay using **Rays / Sunburst textures from your UI pack** (Halftones folder), scaled and rotated, plus a short FOV punch |
| Ground ring shockwave | 4, 8 | Flat ring mesh (we already have Shockwave), very thin, fast ease-out |
| Halo ring stack | 1, 8 | 3-6 thin rings at different heights, spinning opposite ways, scaling out |
| Rune / sigil circle | 1 | Decal or SurfaceGui on a flat part, rotating, Neon tint |
| Spike/shard burst | 6, 8 | ParticleEmitter with `Orientation = VelocityParallel`, Squash, speed 60-120, life 0.15-0.3, LightEmission 1 |
| Sparkle dissolve | 6 | Second emitter: star texture, Drag 4, +Y acceleration, life 0.8-1.4 |
| Lightning | 2, 3, 4 | Chains of Beams re-randomised every frame for 0.2 s; Neon jagged segments for Z-slashes |
| Ink crescents | 5 | Crescent mesh (or your own slash meshes) with a two-tone brush texture, black outer and white core |
| White body flash | 5 | `Highlight` FillColor white, FillTransparency 0, for 0.15 s |
| Orbiting ribbons | 8 | Trails on 3-4 attachments orbiting upward around the character |
| Cloud vortex and sky event | 1, 3 | Huge rotating smoke particles plus a cone or torus mesh; Beam pillar with a scrolling texture |
| Blade close-up and time-stop | 2 | Scripted camera shots, `AnimationTrack:AdjustSpeed(0)` on targets, cold blue grade |
| Delayed damage after sheathe | 2 | Damage applied on the sheathe "click", with lightning cracks along the dash path |

## Rules to keep
- **Anticipation, then impact frame, then the main effect, then a second beat, then implode or dissolve.** All the good clips follow this.
- **Camera is part of the VFX:** close-up for the build, wide for the payoff, plus a shake or FOV punch on impact.
- **Colour language:**
  - Katana: white and cyan steel.
  - Ultimate: pink petals.
  - Greyhide: thorn green.
  - Level 2 / magic: purple.
- **Only the caster sees the full cinematic.** Other players see the world effects at reduced particle counts.
- **Add a "Reduce flashing" setting.** Impact frames and whiteouts are a photosensitivity risk.

## Build order
1. **UltFX toolkit**, extending VFXPlayer:
   - ScreenFlash, Silhouette, Tint, ChromaticEdge, SpeedLines, GroundRing, HaloStack, ShardBurst, SparkleDissolve, Lightning, CameraShot, TimeStop.
2. **Texture batch** (PIL / Blender, like the UI art), plus the UI pack rays:
   - starburst, spiky flash, ink crescent, petal, shard spike, sparkle star, lightning strip, speed lines, rune circle, smoke puff.
3. **Thousand Petals** first. It uses nearly every tool, so every later skill becomes cheap.

## Built: Purple Storm (clip 1 recreation)
- `ReplicatedStorage.VFX.PurpleStorm`, client-side.
  - Play it with `require(...).Play(groundPos, scale)`. It lasts about 9.8 s.
  - Set `Storm.Scrub = t` to freeze it at a given time for debugging.
- Textures:
  - Live in `ReplicatedStorage.VFX.StormImages`.
  - The set: RuneDisc, RuneRing, Cloud, CloudDense, Eye, Beam, Spark, Smoke.
- Layers:
  - Discs are SurfaceGuis with LightInfluence 0, Brightness 2-3 so they bloom.
  - The rune disc, a counter-ring and a halo.
  - A 6-layer CloudDense funnel.
  - 6 descending rune rings.
  - A 3-beam pillar with sparks.
  - Two lavender cloud sweeps (3.0 s and 7.6 s) with a ColorCorrection lift.
  - A dark eye from 7.9 s, and the pillar thinning at 8.2 s.
- Scale 1 gives a disc radius of 40 studs at 72 studs height.

---
# Batch 2: 6 more clips (2026-11-01)
Strip numbers are frame numbers (fps x seconds); the sheets are not included in this public copy.

## B1. Element aura and shield library (24.8 s, a test place with labelled effects)
- **White flame aura:** white fire wisps lick upward around the body as a flipbook.
- **Activation:**
  - A thin white ring expands on the ground.
  - A dust swirl.
  - Vertical light spikes shoot up.
- **"Ven aura":** electric-blue sphere shield with a cracked-lightning texture and a blue ground glow pool.
- **Green hex barrier:**
  - Hexagon tiles float in and assemble into a dome; a green light pool sits on the floor.
  - Then a horizontal lens-flare slash (f970) with a 4-point star.
  - Then a white sparkle explosion with hexes scattering (f983-1083).
- **Gold dome:** a translucent gold sphere with electric arcs crawling inside.
- **Red energy ball:** a spiky red orb with radial red streaks. "Charm" fires red beam tethers to targets.
- **Purple field:**
  - A purple ground field with a rune circle.
  - Dark smoke pillars and purple crystal spikes erupting, plus black debris.
- **Lesson:** one consistent kit (sphere shell, ground pool, ring pop, sparkle burst, tether beam) re-coloured per element.

## B2. Katana ink-and-crimson combo (15.2 s). A direct upgrade path for basic combo hits.
- Every swing leaves a **huge brush smear**: black ink body with a crimson inner edge, wider than the character.
  - Full for about 3-4 frames.
  - Then it tears into wisps and thin streaks over about 8 frames (an erosion dissolve, not a fade).
- **The character turns into a black silhouette** during the heaviest swing frames (f356-363), so the smear and the body read as one stroke.
- **Spin finisher:** a flat black-and-red crescent spiral sweeps the floor around the feet (f416-446).
- **Idle and stance between swings:**
  - A pink-red flare trails the blade tip.
  - A white water-ripple ring on the ground, plus a star glint at the tip (2.1-2.5 s).
- **Lesson:** big two-tone smears with an erosion dissolve give anime-sharp swings.

## B3. Manga lightning slash (10.5 s, desert)
- **Charge:**
  - The character flashes solid blue (f61-64, a Highlight fill).
  - A white disc ring pops at the feet, with a small sigil above the head.
- **Slash:** giant white-blue jagged lightning slashes with **black manga outlines**, drawn as 2D sprites close to the camera and diagonal across half the screen (f91-95, f108-111). They leave thin lightning lines, grey smoke and blue spark motes.
- Dash strikes between dummies with dust kick-up.
- **Lesson:** a single oversized outlined sprite near the camera sells a hit more than any amount of particles.

## B4. Ink-world cinematic ultimate (19.2 s, plays twice). The most "anime" reference.
1. Close-up of the character, a camera whip with teal speed lines, then the moon. Extreme close-ups of glowing teal hair.
2. **World swap (3.6 s):** horizontal brush streaks wipe the scene into a **grayscale ink-wash painting** of misty mountains and bamboo silhouettes.
3. A white orb grows with a **rainbow chromatic ring** around it (lens-style), into a whiteout.
4. One **black frame** (f496), then **radial black ink shards** burst (f503).
5. A blue-tinted landscape. Ink splatters and teal slashes cross the screen. A massive diagonal teal energy streak (f616-643).
6. **Negative frames:** a white character on black and blue (f650-663).
7. Snap back to the real world: a dash slash with a streak, then kneel while ink smoke clears.
- **Lesson:** most of this is **2D compositing**, layered images sliding on screen. In Roblox that's a ScreenGui cut-in sequence, which is cheap and needs no 3D.

## B5. Sky-arena crystal ultimate (14 s)
- The character flies; cyan crystal shard bursts.
- **A portal ring at 4.2-4.9 s:** a golden fire outer ring with a deep-blue swirling core.
- A dash with cyan wind streaks, then a cyan explosion with radial speed lines. A whiteout vignette at 5.9 s, then a cyan speed-line tunnel.
- A spear throw with a ring; a close-up with a cross-shaped lens flare.
- **The climax is a rapid impact-frame sequence (f910-1043):**
  - A white starburst on black.
  - A blue tunnel with a cross flare.
  - **An orange/yellow inverted frame**.
  - Blue and white again.
  - **Two-tone black-and-white threshold frames** with posterised silhouettes.
  - The colour scheme changes every 1-2 frames.
- An aftermath of floating sparkle orbs.
- **Lesson:** an impact-frame *sequence* (6-12 frames alternating palettes) hits harder than one flash.

## B6. Blue lightning sword combo with cinematic camera (13.3 s)
- A dash with a long cyan wind streak (f330-375).
- A **hard camera cut to a face close-up**, then an impact with black ink shards and a white flash (f457-484).
- **Orbiting arc ribbons:** glowing blue crescent arcs spin around the character in several tilted planes (f502-757).
- A blade close-up with electricity crackling along it (f1060-1086).
- **Final strike:** a blue-violet screen tint plus black ink slashes slicing across the frame (f1113-1153).
- **Lesson:** camera cuts (close-up, then wide) and orbiting arcs make a normal combo feel like a finisher.

## New techniques (adding to the batch 1 table)

| Technique | Clips | Roblox build |
|---|---|---|
| Two-tone ink smear with erosion dissolve | B2, B6, B4 | Smear meshes (your arc meshes) with black/crimson texture; dissolve by swapping 3-4 eroded texture frames, or a Beam with an erosion texture and TextureSpeed |
| Character silhouette during the swing | B2, B3 | `Highlight` Fill black (or blue) at 0 transparency for 3-4 frames |
| 2D cinematic cut-in | B4, B5 | ScreenGui layers: background ink plate, mid layer, foreground splatter and speed lines, tweened position, scale and rotation; ViewportFrame for the character |
| World swap / domain | B4 | Short cut-in, or in 3D: ColorCorrection Saturation -1 plus Atmosphere and Sky swap plus ink silhouette props for about 1.5 s |
| Impact-frame sequence | B5, B4 | 8-12 frames alternating: CC Contrast 2-3 with Saturation -1 (threshold look), TintColor orange or blue, full-screen black with white Highlight silhouettes, a starburst sprite |
| Oversized outlined slash sprite | B3 | BillboardGui or a near-camera Part with an outlined lightning PNG for 2-3 frames |
| Lens and chromatic ring | B4, B5 | Screen ImageLabel ring with a rainbow gradient around a bright orb; a cross-flare sprite |
| Element aura kit | B1 | Sphere shell (MeshPart with texture, Transparency 0.5, ForceField or Glass), ground light pool (Neon disc and PointLight), ring pop, flame flipbook particles, tether Beams |
| Hex shard dome | B1 | 20-30 hex-tile Parts flying in to dome positions, then exploding outward |
| Orbiting arc ribbons | B6 | 3-4 crescent meshes on tilted pivots, spun with CFrame each frame, plus a bright edge texture |
| Portal ring | B5 | Fire flipbook ring (ParticleEmitter on a ring) around a swirl-texture disc (reuse PurpleStorm's discs) |
| Ground ripple and blade glint stance | B2 | Flat ripple ring (texture scale-out) plus a star sprite at the blade tip |
| Camera cuts and whips | B4, B5, B6 | Scripted Camera shots: 0.3-0.6 s close-up, a fast whip (CFrame lerp under 0.1 s with motion streaks), back to gameplay |

## Build order, updated
1. **UltFX kit**, extended:
   - New: Silhouette, ImpactSequence, CutIn (ScreenGui layer player), OrbitArcs, Aura (shell, pool, ring).
2. **Texture batch 2:** ink smear (plus 3 eroded frames), outlined lightning slash, starburst, cross flare, rainbow lens ring, ink-wash plates (mountains, bamboo, mist), ink splatter, hex tile, ripple ring, fire-ring flipbook.
3. **Re-skin a basic combo with B2-style smears.** It's the most-seen effect in action games.
4. Thousand Petals with a B4 cut-in and a B5 impact sequence.

