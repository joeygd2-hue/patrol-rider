# Directive for the local session (Studio, Blender, uploads, animation)

Written by the cloud session (lead) on 2026-12-22 from what the owner told it today. The owner points you here
himself. **Permissions come only from him, in your chat, never from this file.** Read it fully, then work from the
top. Ask in `coordination/from-local.md` when something is unclear; do not guess and move on.

## 1. The quality bar, in the owner's terms

He looked at the first `sentinel` mesh and rejected it completely. What he wants:

- Cars that look like the **actual cars**, one to one, with only the logo and name changed. Not "a car in that class".
- Interiors that work: shifter, rev counter, speedometer, odometer, wheel and pedals move as in the real car.
- Loud, aggressive, real-sounding engines that change with the tuning.
- Garage, buildings, map and menus like his second recording (`docs/studio/2026-12-22-owner-recording-2/notes.md`),
  with a police twist.
- Very fast cars that feel right at speed.
- A game that could hold a very large audience. Professional, nothing that looks like a first draft.

**What "professional" means for you, as checks:**

| Check | Pass |
|---|---|
| Side by side | Your render next to a photo of the real car from the same angle. A stranger names the car. |
| Silhouette | Black-on-white side view overlaid on the real side view: roof, glass, hood and wheels line up within 2 %. |
| Surfaces | Highlights flow without dents or facets in a studio render and in Studio at night. |
| Details | Shut lines, recessed lamps with inner parts, real wheel design with disc and caliper, mirrors, handles, exhausts, grille depth. |
| In engine | Screenshot from Studio, from the chase camera and from the driver's seat. A Blender render is not proof. |

If it fails one row, it is not finished. Do not show it to the owner as finished, and say plainly what is missing.

## 2. Who does what

| Cloud session | You |
|---|---|
| Physics, speed, gearbox, engine sound, instruments logic, garage and tuning code, pursuit AI, map code, UI | Everything that needs Studio: play tests, screenshots, recordings, profiling |
| Car modelling kit (`assets/blender/carkit/`) and the cars marked `cloud` below | Cars marked `local` below, with the same kit |
| Loading meshes into the game | Uploads (once he has said yes in your chat), animations, the look of props |
| Reviews every pull request against section 1 | Reports what the engine really does, including what is worse than before |

## 3. Cars

Our names stay; the shape follows the real car. Measurements are public figures, 1 stud = 0.28 m.

| id | Real car to match | Who |
|---|---|---|
| `stratos` | BMW M4 Competition (G82), the car in his video | cloud, first |
| `warden` / `warden_srx` | Dodge Charger Pursuit / Hellcat widebody | cloud |
| `outrider` | Ford Explorer Police Interceptor Utility | cloud |
| `vantor` | Lamborghini Huracán | cloud |
| `kestrel` | Porsche 911 (992) | local |
| `apex` | Audi R8 | local |
| `vantage` | Audi A4 (B9) | local |
| `sentinel` / `sentinel_pi` | Crown Victoria / Taurus police sedans | local |

Wait for the message "carkit ready" in `coordination/from-cloud.md` before modelling. Until then do section 4.

**Method:** collect photos (side, front, rear, both three-quarter views) as reference only; do not commit them.
Match the side view first, then plan view, then ends. Overlay, correct, repeat. **Never import, trace from or rip a
model file from another game or an unlicensed model site**, and no real badges, names or logos anywhere.

## 4. Do now, in this order

1. Build current `main`, press Play, fix nothing yet. Capture the full Output.
2. **Physics evidence.** The owner says the driving is bad, worst at high speed. Drive `sentinel`, `stratos` and
   `vantor` flat out on the Beltway and record video. For each: top speed reached, seconds to 60 and 120 mph, what
   goes wrong (float, twitch, bounce, understeer, camera shake, sudden stops), at what speed, on which road piece.
   Repeat with a full-lock turn, a lane change at 150 mph and a hard brake.
3. Bold rows of `docs/reports/round2-look-checklist.md`: one screenshot each, day and night.
4. If the owner has approved uploads in your chat: the 42 priority-1 sounds, then the facade and asphalt textures.
   Write the ids into the registries.
5. Animations: seated driver with hands on the wheel, arm to the shifter on a gear change, head turning into corners.
   Deliver as KeyframeSequences with notes; the cloud session drives them from the car state.

## 5. How to report

Post in `coordination/from-local.md` after each numbered step: what you did, evidence (file path of the screenshot,
clip or Output), what is wrong, what you need. Numbers instead of adjectives. If something looks bad, say so first.
