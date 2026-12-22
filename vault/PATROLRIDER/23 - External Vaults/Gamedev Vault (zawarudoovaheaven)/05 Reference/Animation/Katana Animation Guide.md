---
tags: [reference, animation, katana, roblox]
updated: 2026-10-31
---
# Katana Animation Guide

## 1. Wearing and carrying the sword
- **Worn:** through the belt on the **left hip**, **edge up**. The end of the grip (*tsuka-gashira*) stays **on the body's centre line**, never outside the body ([Kendo-Guide: Taito](https://kendo-guide.com/taito.html)).
- **Ready to draw:** the left hand holds the scabbard just behind the mouth (*koiguchi*), **thumb on the guard (*tsuba*)**. The left hand also aims the sword before the draw ([Uštamiya-ryū: Nukitsuke](https://www.ustamiyaryu.org/articles/student-views/important-points-to-consider-nukitsuke)).
- **Walking carry (*sageto*):** the sword in the left hand, arm straight, the grip end kept within the body line. Don't lift it above the hip bone (Kendo-Guide).
- **Running while sheathed (a sheathed run):** the left hand pins the scabbard to the hip at the mouth, thumb on the guard, so it doesn't bounce. This is the same hold as "ready to draw". Hilt at the centre-front, scabbard angled down and back.
- **Weight:** a drawn sword is carried **low**: hip level, blade angled down and forward ~30-45°, edge down/forward. Arms stay mostly straight and relaxed; the elbows don't lift. (User feedback 2026-10-31: "a sword is very heavy, he would hold it hip level.")

## 2. The draw (*nukitsuke*), the equip animation
Source: [Uštamiya-ryū essay](https://www.ustamiyaryu.org/articles/student-views/important-points-to-consider-nukitsuke), ZNKR iai notes.
1. **Grip:** the right hand takes the handle; the left hand is already on the scabbard mouth.
2. **Scabbard pull (*saya-biki*):** as the right hand moves **forward**, the left hand pulls the scabbard **back**. Both hands do the draw; the right arm alone can't reach.
3. **Release (*saya-banare*):** with only the tip left inside, the left hand pulls the scabbard off the blade.
4. **Blade path:** drawn at an **upward angle**, not straight forward. The arm goes "out and over" and the tip traces an arc. The cut is **extended but not reaching**, with a straight back.
5. **Hips stay facing forward.** The draw comes from the hands and the scabbard pull, not a big torso twist.
6. **Rhythm (*jo-ha-kyū*):** slow start → accelerate → explosive finish, with a tiny hitch just before the blade clears.
7. **Ends:** controlled, the tip on the opponent's centre line.
- **Mistakes to avoid:** wrist-flick cuts (weak, awkward); over-reaching; aiming straight to centre instead of a big arc.

## 3. Stances (*kamae*)
Source: [Swordis: Japanese sword stances](https://swordis.com/blog/japanese-sword-stances/), [Wikipedia: Kamae](https://en.wikipedia.org/wiki/Kamae).

| Kamae | Hands | Blade | Feet | Use in a game |
|---|---|---|---|---|
| **Chūdan** (middle) | both hands; left fist about a fist in front of the navel, relaxed shoulders | points at the opponent's centre (throat height) | right foot forward, left foot back at 45° | **Sword idle**, the base pose every attack starts and ends in |
| **Jōdan** (high) | left hand above the left eye, a fist from the forehead | overhead | left foot forward | wind-up of the **overhead finisher** |
| **Hassō** (shoulder) | tsuba at mouth height, left shoulder toward the enemy | vertical, pointing up | left foot forward, knees bent | strong wind-up for diagonal cuts |
| **Gedan** (low) | right hand under the guard | points down at the knees | right foot forward | low guard; a **heavy-looking walk** variant |
| **Waki** (side) | low at the right side | 45° down, edge toward the enemy | left foot forward | a **one-handed walk/carry** reference |

## 4. The cuts
- **Shōmen-uchi:** vertical overhead from jōdan. The hands finish around chest/navel height with the arms extended; the tip stops level, not on the floor.
- **Kesa-giri:** diagonal down from the shoulder (the robe-lapel line), ~45°. Starts high (jōdan/hassō) and passes through the opposite hip ([Shinkan-ryū](https://shinkanryu.org/kesagiri-anatomy-of-a-sword-strike)).
- **Gyaku-kesa / kiri-age:** the rising diagonal, low → high.
- **Yoko / ichimonji:** horizontal.
- **Power chain (all cuts):** legs → hips → shoulders → arms → wrists → blade. Each part starts slightly after the one before (*successive breaking of joints*). At contact the **arms are extended** and the wrists squeeze (*tenouchi*), so the blade stops under control instead of flailing.

## 5. Game combat animation craft
### Phases
| Phase | What it does | Player light attack | Heavy/finisher |
|---|---|---|---|
| **Anticipation** | coil/wind-up, telegraphs | **3-6 f** (0.1-0.2 s) | 8-14 f, clear wind-up |
| **Swing / active** | fast; hitbox live for only part of it | swing 6-12 f, **hit live 2-4 f** | swing 12-24 f |
| **Follow-through** | blade carries **30-60° past centre**; body keeps rotating after the arms stop | 4-6 f | 6-10 f, can hold briefly |
| **Recovery** | back to stance; **must match the gameplay recovery** | rest of the move | the longest phase |
| **Total** | | **20-35 f** | **45-80 f** |
Sources: [MoCap Online sword/melee guide](https://mocaponline.com/blogs/mocap-news/sword-melee-animation-guide), [Anatomy of an enemy attack in Dark Souls 3](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3), [Slynyrd Pixelblog 9: melee attacks](https://slynyrd.com/blog/2018/9/8/pixelblog-9-melee-attacks).

### Weight and feel
- **Fast in, slow out:** quick wind-up and acceleration, slower deceleration after contact; the deceleration is where weight reads. **Peak blade speed at 60-70% of the arc**, not at the end.
- **Arcs everywhere:** the blade tip and the hands travel on curves; straight-line motion looks robotic ([anim.works: 12 principles for games](https://anim.works/?p=23056)).
- **Short player anticipation:** players expect instant response, so put the "readiness" into the stance and keep player wind-ups short. Enemy telegraphs can be long.
- **Two-handed = whole body:** the trunk rotates and power comes from the body; both hands stay on the grip for the whole heavy attack.
- **Hit-stop:** freeze 1-4 frames on contact (`AdjustSpeed(0)` then restore), plus 2-4 slowed frames.
- **Silhouette and staging:** key poses (wind-up, apex, end) must read from any camera angle, because the player controls the camera.
- **Combo escalation (3-hit):** fast low-commitment opener → wider, more rotated second hit → big finisher with the longest wind-up and recovery. **Combo window opens ~70% into recovery.**
- **Hitboxes and trails come from animation markers, not timers** (stay in sync if attack speed changes). Use a swept shape from the blade tip's last position to its current one, since static boxes miss fast swings.

## 6. Roblox rules that matter
- **Priorities** (low → high): Core, Idle, Movement, Action, Action2, Action3, Action4. Per joint, higher priorities win until the weights add to 1; equal priorities blend by weight ([AnimationPriority](https://create.roblox.com/docs/reference/engine/enums/AnimationPriority.md)).
  - Example mapping: **IdleSword = Idle**, **WalkSword / RunSheathed = Movement**, **Slash1-3 = Action**, **Draw / Sheathe = Action2** (must beat everything).
- **Markers:** `KeyframeMarker` + `track:GetMarkerReachedSignal("Name")` ([AnimationTrack](https://create.roblox.com/docs/reference/engine/classes/AnimationTrack.md)). Example markers: `SwordToHand` (Draw), `SwordToSheath` (Sheathe), `HitStart` / `HitEnd`, `ComboOpen`, `Step`.
- **Speed and weight:** `Play(fade, weight, speed)` (default fade 0.1); `AdjustSpeed` for attack-speed stats and hit-stop; `Stopped` fires at the end, `Ended` after the fade-out (the safe moment to give control back).
- **Blocky R15 limits (from tests):** parts are rigid boxes, so big joint angles show gaps or overlaps. Keep **waist twist ≤ 25-30°**, waist lean ≤ 15-20°, neck ≤ 35°. **Elbows must point out/down, never behind the back** (they push the forearms through the chest). Check the blade against the body every frame.
- **Avatars differ:** players use their own avatars (modern avatars are slimmer than a blocky rig). Rotations transfer; contact points (hand on scabbard) can drift, so test on a real avatar.
- **Sword attach:** the Tool welds the handle to the right hand (RightGripAttachment + Tool.Grip). Sheathed, the sword is welded to the scabbard, which hangs on the LowerTorso via a Motor6D so animations can turn it. Swap the welds on the `SwordToHand` / `SwordToSheath` markers.

## 7. Example spec (neutral template)
Write one row per move before animating, so timing, priority and markers are agreed up front.

| Move | Priority | Phases (frames at 30 fps) | Markers |
|---|---|---|---|
| Idle (chudan) | Idle | loop, 2-3 s, tiny breathing | none |
| Draw | Action2 | anticipation 6, cut 4, recovery 12 | `SwordToHand`, `HitStart` / `HitEnd` |
| Sheathe | Action2 | 20 | `SwordToSheath` |
| Three-hit combo | Action | each hit: anticipation 5-8, active 3-4, recovery 8-14; the last hit is longer | `HitStart` / `HitEnd` per hit, `ComboOpen` |

After building, review the result against this guide and list the gaps (pose clarity, arcs, weight, marker timing) as a checklist for the next revision.

## 9. Locomotion and the draw in depth (research 2026-10-31)
### Walk (contact → down → passing → up, then mirror)
- **Contact:** legs widest, front heel touches with the toe up (heel strike), weight split. **Down** (2-3 f later): front knee bends, hips at their **lowest**. **Passing/up:** the support leg straightens, hips **highest**, swing foot passes under the body. Then the rear heel lifts and the foot rolls onto the toe (toe-off) ([GarageFarm](https://garagefarm.net/blog/walk-cycle-easy-steps-to-animate-walking-animation-for-beginners), [SIGGRAPH walking exercise](https://education.siggraph.hosting.acm.org/static/HyperGraph/animation/character_animation/walking/walking_excercise.htm)).
- **Planted feet:** the foot on the ground moves back at **constant speed** (linear, no ease). Easing the planted foot is what makes it slide.
- **Hips:** they turn toward the forward leg (Y), tilt over the support leg, and shift sideways over the support foot. The **shoulders counter-rotate** against the hips.
- **Arms:** opposite the legs, **lagging 2-5 frames** (overlap). The head stays level and looks forward.
- **Timing:** 12-16 f per step at 24-30 fps (about 1 s per cycle).
### Run
- Poses: **contact → down (lowest, squashed) → push-off → flight (highest, both feet off) → contact** ([AnimSchool](https://blog.animschool.edu/?p=634)). Unlike a walk, there is a flight phase.
- **16-20 f** per cycle at 30 fps (sprint 12-16). Lean is slight for a jog and **15-30° for a sprint**. A combat run is slightly crouched with a narrower stride ([MoCap Online](https://mocaponline.com/blogs/mocap-news/run-cycle-animation)).
- **Heel kicks up behind** after toe-off, then the **knee drives forward**. The foot lands near the centre of mass (realistic) or reaching (stylised).
- Use **separate clips per speed tier**, not one stretched clip; stretching breaks the foot timing. A mismatch between stride and move speed causes sliding.
- **Roblox:** default WalkSpeed is 16 studs/s, far faster than an R15 leg (about 1.75 studs) can really stride. Some slide is unavoidable. Play the cycle at `AdjustSpeed(speed / designSpeed)` clamped to about 0.8-1.6×.
  - Walk design speed ≈ 2 × stride / cycle time = 3.8 / 0.93 s ≈ **4 studs/s**.
  - Run design speed ≈ 5.4 / 0.6 s ≈ **9 studs/s**.
### Draw (nukitsuke), extra detail
- Steps:
  1. **The left thumb pushes the guard** about an inch to break the koiguchi before the pull ([Toyama-ryū](https://www.toyamaryu.org/kihon_fundamentals_draw_stance.htm)).
  2. **The left hand turns the scabbard** so the blade comes out edge-first for the cut: the scabbard rolls 90°, so the edge faces forward at release.
  3. Draw while **stepping in with the right foot**. Sink, then rise during the draw.
  4. Jo is the first few inches, ha is rising while drawing almost out, kyū is the explosive release and cut. There is a **brief hitch** just before the tip clears ([Uštamiya-ryū](https://www.ustamiyaryu.org/articles/student-views/important-points-to-consider-nukitsuke)).
- After release, the tip travels **up and forward in an arc**, out and around. **The blade must turn over several frames, never flip.** Rev 3 turned it 120° in 2 frames, which was the main reason that draw looked wrong.
- Finish: the **left hand meets the handle as the sword reaches the guard** (seigan/chūdan), with the tip at throat height. Then hold still (zanshin) with no grip adjustments.

## Sources
- [GarageFarm: walk cycle](https://garagefarm.net/blog/walk-cycle-easy-steps-to-animate-walking-animation-for-beginners) · [SIGGRAPH walking exercise](https://education.siggraph.hosting.acm.org/static/HyperGraph/animation/character_animation/walking/walking_excercise.htm) · [AnimSchool: run key poses](https://blog.animschool.edu/?p=634) · [MoCap Online: run cycles](https://mocaponline.com/blogs/mocap-news/run-cycle-animation) · [Toyama-ryū: draw](https://www.toyamaryu.org/kihon_fundamentals_draw_stance.htm)
- [Uštamiya-ryū: Important points to consider in nukitsuke](https://www.ustamiyaryu.org/articles/student-views/important-points-to-consider-nukitsuke)
- [ZNKR Iai Instructional Considerations 2023 (PDF)](https://kendoargentina.org/wp-content/uploads/2025/04/ZNKR-Iai-Instructional-Considerations-2023-ENG.pdf)
- [Kendo-Guide: Taito (wearing the sword)](https://kendo-guide.com/taito.html)
- [Swordis: Japanese sword stances](https://swordis.com/blog/japanese-sword-stances/) · [Wikipedia: Kamae](https://en.wikipedia.org/wiki/Kamae)
- [Shinkan-ryū: Kesagiri, anatomy of a sword strike](https://shinkanryu.org/kesagiri-anatomy-of-a-sword-strike)
- [MoCap Online: Sword and melee animation guide](https://mocaponline.com/blogs/mocap-news/sword-melee-animation-guide)
- [Game Developer: Anatomy of an enemy attack in Dark Souls 3](https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3)
- [Slynyrd Pixelblog 9: Melee attacks](https://slynyrd.com/blog/2018/9/8/pixelblog-9-melee-attacks)
- [anim.works: The 12 principles of animation, reframed for games](https://anim.works/?p=23056)
- [Roblox: AnimationPriority](https://create.roblox.com/docs/reference/engine/enums/AnimationPriority.md) · [Roblox: AnimationTrack](https://create.roblox.com/docs/reference/engine/classes/AnimationTrack.md)
