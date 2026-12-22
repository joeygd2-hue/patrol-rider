---
tags: [reference, vfx]
created: 2026-10-31
---
# VFX Guide

## 1. Core principles (what every good effect does)
- **Gameplay first.** An effect's job is to tell the player something: *you hit*, *you got hit*, *dodge this*, *this is powerful*. Pretty but unclear is a failure ([VFX Apprentice: artistic principles](https://www.vfxapprentice.com/blog/five-artistic-principles-gaming-vfx)).
- **Shape** is the main language. Players read silhouettes before colour.
  - **Sharp/angular** = danger or damage.
  - **Round/soft** = heal or buff.
  - **Arcs** = motion.
  - **Inward pull** = charging.
  - **Outward burst** = release.
- **Value (brightness) leads the eye.** The brightest thing on screen should be the most important. Budget brightness: the player's hit and the enemy's warning get it, ambient effects don't.
- **Colour:** one main and one secondary colour per effect, chosen from a palette for the whole game (§7). Complementary colours make an effect pop.
- **Composition:** aim the effect so it points the eye where it matters (toward the target, the hit point, the danger zone).
- **Timing has three phases** ([VFX Apprentice: timing](https://www.vfxapprentice.com/blog/the-soul-of-effects-what-is-timing-in-vfx)):
  1. **Anticipation:** the build-up, which tells the player something is coming. Instant effects skip it.
  2. **Impact:** the peak "pop". The fastest, brightest frames.
  3. **Dissipation:** the fade-out. Reduce some layers before others for a pleasant outro, and never just vanish.
  - **Fast in, slow out:** the impact happens in 1-3 frames, the fade over 0.2-0.6 s. Mix fast and slow elements in one effect.
  - **Heartbeat trick:** pulses faster than a heartbeat feel aggressive (attacks). Heals and buffs pulse below 60 BPM.
- **Short-lived = clean.** Particles that linger clutter the screen. The less time on screen, the clearer the fight.
- **Layering:** a standard effect is built from 3-4 layers.
  1. **Core flash:** white-hot, 1-3 frames.
  2. **Main shape:** the slash arc, the ring, the burst.
  3. **Secondary:** sparks, shards, debris. Fast, many, small.
  4. **Residue:** smoke, embers, dust. Slow, few, soft, fading.

## 2. Anime techniques (and how they translate to a game)
- **Smear frames.** One or two frames where a fast-moving thing is stretched or duplicated along its path. There are two kinds: stretched in-betweens and multiples ([CG Wire](https://blog.cg-wire.com/smear-frames/)). In 3D games the equivalent is the **slash arc mesh**: a crescent that exists for 2-4 frames along the blade path. It is what makes anime sword swings readable.
- **Speed lines.** Straight streaks radiating from or along the motion. In-game they are a camera-facing particle burst of thin stretched streaks, or a screen-edge overlay during a dash or charge.
- **Impact frames.** On a huge hit, the screen goes for 1-3 frames to a high-contrast black-and-white or inverted image with the silhouette in white and black outlines (JJK's Black Flash, Dragon Ball). In Roblox this is done with ColorCorrection plus a white `Highlight` on the characters, black lighting and speed-line particles. **Plan the exact frame count first** ([DevForum: impact frames](https://devforum.roblox.com/t/advanced-impact-frames/<id>)). Use it only on finishers and boss moments.
- **Hand-drawn 2D effects in 3D.**
  - Demon Slayer's water breathing waves are mostly **hand-drawn**, with only a little 3D in the final shot ([ANN interview](https://www.animenewsnetwork.com/feature/2019-08-28/interview-demon-slayer-producer-yuma-takahashi/.149177)).
  - Disney's real-time *Myth: A Frozen Tale* kept its 2D look with **hand-drawn flipbooks on camera-facing cards**, hand-drawn ripples, and trails textured along their UVs ([Disney SIGGRAPH 2020](https://media.disneyanimation.com/technology/publications/2020/siggraph_2020_MYTH_FX_talk.pdf)).
  - Lesson: stylised, drawn textures on simple meshes, particles or cards beat realistic simulation for an anime look.
- **SAO sword skills** (the genre's reference, from the series):
  - The blade **glows in a skill-specific colour** while the skill runs.
  - The player starts the skill with a **pre-motion** (a stance), then the system takes over and drives the move.
  - After the skill, the attacker is briefly stuck in a **post-motion delay**.
  - In game terms: the glow says "skill active, unblockable path", and the post-skill delay is the punish window. The glow colour tells skills apart.
- **Kanji / kiai text and stylised sparks:** star-shaped glints on a blade, a big brush-stroke kanji or onomatopoeia on a crit. These are very cheap (one billboard) and very anime.
- **Glint on a sharp edge:** a single 4-point star sliding along the blade after a draw or a sheathe. It says "sharp" instantly.

## 3. Sword VFX toolkit
| Effect | What it is | When (typical animation marker) | Notes |
|---|---|---|---|
| **Blade trail** | Roblox `Trail` between two attachments on the blade (base + tip) | On from the swing start to the end of the follow-through | Lifetime 0.12-0.2 s, width tapering to 0, white core → tinted edge, `LightEmission` 1 in dark areas. A trail on all the time looks like a glow stick; only during swings. |
| **Slash arc** (smear) | Crescent mesh with a gradient texture, spawned along the swing plane | At `HitStart`, life 0.15-0.25 s | Scale it up 10-20% while fading. Rotate it to the swing plane. The main "anime slash" read. |
| **Hit spark** | Burst of 8-20 thin streak particles (`VelocityParallel`), plus a small round flash | At the hit point, on a confirmed hit | 0.1-0.25 s life, high speed + drag. Colour by material (metal = orange-white, flesh = light shards). |
| **Hit flash** | The target goes white for 2-3 frames (`Highlight` fill white, or Neon swap) | On damage | ~80 ms. Restart, don't stack. Flash the target, **not the whole screen** ([Uhiyama: hit feedback](https://uhiyama-lab.com/en/notes/unity/unity-game-feel-hit-feedback/)). |
| **Hit-stop** | Freeze or slow both attacker and target | First and last hit of a combo | Weak 0-0.03 s, strong 0.05-0.08 s, crit 0.1-0.15 s. A third-hit finisher can already hold 3 frames. Skip it on middle hits or the combo feels sluggish. |
| **Camera shake** | Small positional/rotational kick | Finishers and big hits only | Weak 0.1-0.2, strong 0.3-0.5 (relative). Add a settings toggle. Don't shake on every hit. |
| **Parry / deflect** | Bright orange-white spark burst + expanding ring + a short hit-stop + a sharp metal "ting" | When blades meet | The sound sells it as much as the sparks. Sekiro's fights are described by their "ringing song of steel" ([SuperJump](https://www.superjumpmagazine.com/the-art-and-science-of-sekiros-combat/)). |
| **Ground crack / shockwave** | Decal or flat mesh ring + debris chunks + dust puff | Heavy finishers, plunges | Ring expands fast and fades slow. Debris obeys gravity. Dust lingers longest. |
| **Iai flash** | Thin horizontal line of light across the cut path, then a delayed wound flash on the target | The draw-cut (Draw `HitStart`) | The classic "he already cut you" anime moment: the line first, the damage 0.2-0.4 s later. |
| **Sheathe click** | Tiny glint at the scabbard mouth + "chin" sound | `SwordToSheath` | Optional: delayed damage triggers on the click (anime trope; great for a special skill). |
| **Skill glow** (SAO) | The blade's Neon/Highlight tint + a coloured trail | While a sword skill runs | One colour per skill family. |

## 4. Hit feel ("juice"): the checklist
- Every hit gets **VFX + SFX + a reaction animation** together. Missing any one makes hits feel weak.
- **Sound** layers: swing whoosh → impact thud → material ring. Randomise pitch ±5%. Cap simultaneous sounds so stacked hits don't clip ([Uhiyama](https://uhiyama-lab.com/en/notes/unity/unity-game-feel-hit-feedback/)).
- **Numbers / damage pop** (MMO staple): a short rise + fade with a crit size bump.
- **Escalation:** hit 1 < hit 2 < hit 3. Each combo hit is bigger (more sparks, brighter, more shake on the last). The finisher earns the impact frame.
- Spawn effects at the **closest point** between blade and target, not at the target's centre.

## 5. Enemy telegraphs (readability for an MMO)
- The enemy's **wind-up shows on the body** (pose plus a glow, e.g. the enemy's eyes flare) **and on the ground** (an area marker).
- **Ground markers** ([VFX Apprentice: AoE](https://www.vfxapprentice.com/blog/area-of-effect-aoe-in-games)):
  - Clear, sharp-edged shapes: circles, cones, lines, rectangles.
  - Bright colours that contrast with the ground.
  - Show **when** it fires, not just where. We'll use a **fill that grows from the centre or start to the edge** and fires when full.
  - Size trick: the player's own marker is drawn slightly **smaller** than the real hitbox (edge hits feel generous). The enemy marker is slightly **larger** (dodges feel like close calls).
- **Colours:** enemy danger = red/orange; player and ally = cool colours (cyan, white, leaf green). Never use enemy red for player effects.
- **Timing (rule of thumb):** about 0.4-0.6 s for normal enemy attacks, 0.8-1.5 s for big ones. Faster or skipped telegraphs belong only to "elite" enemies. Pair every telegraph with a sound cue.
- **Restraint:** telegraphs must be distinct but not so flashy they hide the fight.

## 6. Magic and elements: shape and colour language
| Element | Shape | Colour (core → edge) | Motion / timing | Good for |
|---|---|---|---|---|
| **Fire** | Teardrop tongues, flickering upward, embers | white → yellow → orange → red, smoke dark | Fast flicker, rises. Embers drift slow. | Burn, explosions |
| **Ice** | Hard angular crystals, shards, frost decals | white → cyan → deep blue | Sudden snap-in, slow melt-out, little motion | Freeze, slows, shields |
| **Lightning** | Jagged branching lines (`Beam` with zig-zag attachments), sparks | white → electric blue/violet | 1-3 frame flicker, re-randomised each frame, instant | Chains, stuns |
| **Wind** | Curved streaks, spirals, leaves caught in it | pale white/green, mostly transparent | Smooth, fast arcs | Dashes, knockback, nature-themed areas |
| **Water** | Flowing arcs, splashes, ripples, hand-drawn style (Demon Slayer) | white foam → light blue → deep blue | Flowing, follows the blade | Combo skills, sword "breathing" styles |
| **Earth** | Chunky rocks, pillars, cracks, dust | brown/grey, dust beige | Heavy: fast up, gravity down, dust lingers | Ground slams, walls |
| **Nature** | Leaves, petals, vines, pollen motes | gold-white → leaf green | Gentle drift, spirals | Heals, buffs, a forest-style area's identity |
| **Holy / light** | Radial rays, rings, feathers, crosses of light | white → gold | Slow build, bright bloom, soft fade | Heals, revives, boss phases |
| **Void / dark** | Inward-pulling swirls, cracks in space, black smoke | **black core with a bright purple/crimson rim** | Pulls in (anticipation), bursts out | Later-level enemies, curses |
- **Dark effects need a bright rim** or they disappear against dark levels. Pure black smoke reads only against bright backgrounds.
- **Bright vs dark levels** (when a game moves from bright to dark areas):
  - **Additive glow (`LightEmission` = 1) washes out on bright grass and sky.** In bright areas use normal blending with darker outlines or edges and more opacity.
  - Additive glow is perfect in dark areas.
  - Consider a per-zone VFX setting (glow strength and outline on/off).

## 7. Example palette (draft)
- **Player physical (katana):**
  - Trail: white core → pale steel blue `#CFE3FF`.
  - Hit sparks: warm white `#FFF2C8` → orange `#FFB050`.
- **Player skills (SAO-style glow), one colour per family:**
  - green `#7FBF7A`: basic skills.
  - Azure `#5B9BFF`: speed and dash skills.
  - Gold `#E3B85A`: heavy and finisher skills.
  - Violet `#B07CFF`: later-game dark arts.
- **Enemy danger:** red `#E0554B` → orange. Enemy glow eyes: amber/red.
- **Death:** pick one signature (for example a white-blue glow that breaks into light shards) and use it for every enemy death.
- **Heal / buff:** soft green-gold, slow pulse.

## 8. Roblox tech: how to build each kind
- **ParticleEmitter** ([skill notes](https://skillselion.com/skills/nonlooped/roblox-suite/roblox-vfx)):
  - Parent it to an **Attachment** (aim it by rotating the attachment). Use a tiny invisible part for Sphere/Cylinder shapes.
  - **Bursts:** Rate 0 plus `:Emit(n)` fired from an animation `KeyframeMarker`.
  - Key properties:
    - `LightEmission` 1 = additive glow.
    - `LightInfluence` 0 + `Brightness` for emissive effects.
    - Orientation `VelocityParallel` for sparks and streaks.
    - `ZOffset` for layering.
    - `Drag`, `Acceleration` for gravity and slowdown.
    - `Squash` for stretch.
    - `TimeScale` for slow-mo during hit-stop.
    - `LockedToPart` for auras.
  - Texture: grayscale with colour from a `ColorSequence`, so one texture serves many effects.
  - **Limits:** about 400 particles per emitter on desktop and about 100 on mobile. Density should come from size and texture, not rate.
  - **Flipbooks:** 2×2 / 4×4 / 8×8 grids. Custom grids (up to 64×64, non-square) are in client beta ([DevForum](https://devforum.roblox.com/t/client-beta-optimize-your-particle-animations-with-custom-flipbook-layouts/<id>)). Flipbooks max out at **30 fps**, use a lot of memory, and older phones disable them.
- **Trail:** ribbon behind two attachments ([docs](https://create.roblox.com/docs/effects/trails)). Use `Lifetime` (short = snappy), a transparency `NumberSequence` and `FaceCamera` so it never disappears edge-on. Toggle `Enabled` with the swing markers.
- **Beam:** ribbon between two attachments with **Bézier curves** (`CurveSize0/1`), tapering widths and texture repeat modes ([docs](https://create.roblox.com/docs/effects/beams)). Good for lightning (several short segments re-randomised), tethers, laser lines and ground-marker edges.
- **Mesh effects** (the standard in anime Roblox games): slash crescents, rings, spheres and spikes made in **Blender**. Animate them with `TweenService` (size up, transparency to 1, small rotation). Use Neon material or a texture with `LightInfluence`-style glow. They're easier to aim than decals; particles are cheaper ([DevForum: animated slashes](https://devforum.roblox.com/t/how-to-make-animated-slashes-20/<id>)).
- **Highlight:** outline plus fill, used for hit flashes, impact-frame silhouettes and "targeted" outlines. There's a client cap of **255 Highlights**, and disabled ones still count, so reuse them.
- **Lights:** a `PointLight` that flashes for 0.1 s on big hits makes the world react.
- **Post effects:** `ColorCorrectionEffect` for impact frames, low-HP desaturation and level moods. `BloomEffect` for glow in dark levels. `BlurEffect` for menus or a dazed state. Tween them back quickly.
- **Networking:** the server decides hits. It fires a RemoteEvent and **each client spawns the effect locally**. Particles don't replicate anyway.
- **Performance:**
  - **Pool** effect templates and clean up with `Debris`/`task.delay`.
  - Disable far emitters (100-300 studs) and halve their rate at half that distance.
  - `ContentProvider:PreloadAsync` the textures.
  - Watch fill-rate and overdraw in Stats, and test on the lowest quality level and a phone.
- **Asset workflow:** paint textures in Photopea or Canva (grayscale, soft alpha). Model meshes in Blender (we already have the pipeline). Keep textures 256-512 px; 1024 max.

## 9. Accessibility and safety
- **Flashing:** Japanese broadcast rules (after the 1997 Pokémon incident) limit flashing to about once every 10 frames at 30 fps (≈ 3 per second), and fast **red-blue** flicker is the classic trigger ([Anime Corner](https://animecorner.me/what-is-anime-dimming-and-why-is-it-porygons-fault/)). Keep full-screen flashes and impact frames to ≤ 3 per second, never strobe red/blue, and add **"Reduce flashing"** and **"Screen shake"** settings.
- Don't rely on colour alone. Telegraph shapes and sounds must work for colour-blind players.

## 10. Example spec (neutral template)
Fill a table like this for each move before building it, so every VFX beat is tied to an animation marker.

| Move / event | Marker | VFX | SFX |
|---|---|---|---|
| **Draw** (equip) | the frame where the hand reaches the hilt, then the cut frame | A glint runs up the scabbard mouth. At the cut: a thin **flash** line, a short trail and a small wind burst. If the cut hits, add a hit spark. | Light metallic draw |
| **Level up / skill unlock** | none | Rising motes and a ring at the feet, then a short column of light. Slow pulse (under 60 BPM). | Soft chime |

## 11. Study list (games and anime to look at, and why)
- **Sekiro:** deflect sparks and sound, a kanji danger warning for unblockable attacks.
- **Elden Ring / Dark Souls:** restrained physical hits, magic with clear shapes, boss telegraphs.
- **Ghost of Tsushima:** standoffs, iai cuts, wind and leaves as part of combat.
- **Genshin Impact / Honkai: Star Rail / Zenless Zone Zero / Wuthering Waves:** anime-cel elemental VFX and colour coding per element, parry flashes, ultimate cut-ins.
- **Devil May Cry 5 / Bayonetta:** combo escalation, style-driven slash arcs.
- **SAO games** (*Hollow Realization*, *Fatal Bullet*): sword-skill glow and post-motion delay.
- **Anime:** Demon Slayer (hand-drawn elemental breathing), Jujutsu Kaisen (Black Flash impact frames), Solo Leveling (shadow/void effects, system windows), Bleach TYBW (stark black-white contrast).
- **Roblox:** Deepwoken (dark fantasy, restrained). Anime battlegrounds games (mesh slashes, craters, impact frames; show what's possible, often too loud for us).

## 12. Build order (proposal)
1. **Texture kit:** soft glow, spark streak, slash gradient, ring, dust puff (4x4 flipbook), leaf, star glint, crack decal. **Mesh kit:** crescent slash (3 sizes), ring, shockwave cone.
2. **Hit framework:** a client `VFXService` (pool, spawn at a point/attachment, bind to animation markers) + a hit flash + hit-stop + shake with settings.
3. Weapon: trail + slash arcs + sparks + a finisher (crack, impact frame).
4. One enemy: charge telegraph + hit reaction + the death effect.
5. Draw flash + sheathe glint + footstep dust.
6. First skill with a coloured glow, then more elements as the areas darken.

## Sources
- [VFX Apprentice: artistic principles of game VFX](https://www.vfxapprentice.com/blog/five-artistic-principles-gaming-vfx)
- [VFX Apprentice: timing](https://www.vfxapprentice.com/blog/the-soul-of-effects-what-is-timing-in-vfx)
- [VFX Apprentice: area of effect](https://www.vfxapprentice.com/blog/area-of-effect-aoe-in-games)
- [Uhiyama Lab: hit feedback](https://uhiyama-lab.com/en/notes/unity/unity-game-feel-hit-feedback/)
- [CG Wire: smear frames](https://blog.cg-wire.com/smear-frames/)
- [DevForum: impact frames](https://devforum.roblox.com/t/advanced-impact-frames/<id>)
- [DevForum: animated slashes](https://devforum.roblox.com/t/how-to-make-animated-slashes-20/<id>)
- [DevForum: custom flipbook layouts](https://devforum.roblox.com/t/client-beta-optimize-your-particle-animations-with-custom-flipbook-layouts/<id>)
- [Roblox VFX skill notes](https://skillselion.com/skills/nonlooped/roblox-suite/roblox-vfx)
- [Roblox docs: trails](https://create.roblox.com/docs/effects/trails)
- [Roblox docs: beams](https://create.roblox.com/docs/effects/beams)
- [Disney: Myth stylized real-time FX (SIGGRAPH 2020)](https://media.disneyanimation.com/technology/publications/2020/siggraph_2020_MYTH_FX_talk.pdf)
- [ANN: Demon Slayer producer interview](https://www.animenewsnetwork.com/feature/2019-08-28/interview-demon-slayer-producer-yuma-takahashi/.149177)
- [SuperJump: Sekiro's combat](https://www.superjumpmagazine.com/the-art-and-science-of-sekiros-combat/)
- [Anime Corner: anime dimming](https://animecorner.me/what-is-anime-dimming-and-why-is-it-porygons-fault/)

