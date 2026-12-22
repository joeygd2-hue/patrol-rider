# Reference round 2: three new recordings from the owner and one video review (2026-12-22, local session)

The owner sent three phone recordings and a link, and said: the game should look almost exactly like No Hesi and
Ghost Driver. This is what they show, measured frame by frame (one frame every 3 s, 50 frames), and what the review
says in my own words. No footage from other games is in this repository.

| Source | Length | What it is |
|---|---|---|
| Recording A | 56 s | No Hesi (Assetto Corsa, the Tokyo expressway map) by day, chase camera, 190 to 230 km/h through traffic |
| Recording B | 32 s | No Hesi from the driver's seat: cabin, mirrors, weather turning from sun to storm, a crash |
| Recording C | 57 s | the review video played on a phone: Ghost Driver's lobby, garage, cabin, tuning menus, dealership |
| Video | 10:00 | "I Played Roblox Ghost Driver For The FIRST TIME" (ImSincero, Aug 2026, 220,000 views), score 8 out of 10. Read as a transcript |

## What the review praises, and what it faults

| Praised | Faulted |
|---|---|
| The lobby: a clean spawn area with big leaderboards standing in the world (top combos of the month, top racers, fastest laps) | Night is too dark |
| Car models, and the sound of each car | Few cars in the dealership, high prices |
| A dash screen that works: messages, a video app | The rear camera on that screen does not work; wheel buttons do nothing |
| Exhaust tuning with an equaliser (pops, mid, bass), sport and delete exhausts | The aftermarket rims look poor |
| Plate styles by region, window decals, body kits, engine stages locked by level | One sky option (galaxy) looks wrong |
| Handling: slides that can be held, a drift mode and traction control you can switch off, a chase camera that keeps the car steady in frame | Bumps in the road that upset the car at speed (also the top complaint in the comments) |
| Dense traffic, a points and combo system, losing the combo in a crash | Driving from the cabin is harder than from behind |
| Sky choices (sunset, cloudy, night), crash sounds | |
| Rain: puddles, drops on the windscreen, wipers that move and make sound, lightning that flashes the whole map | |
| A highway race with its own gate and lap board | |

## What the frames show, by subject

| Subject | In the references | In ours today (main 829dfd8) | Who |
|---|---|---|---|
| **Lobby** | flat paved plaza by day, parking bays with rounded line ends, two or three leaderboards about 3 car lengths wide on dark purple boards with gold top rows and a prize footer, a yellow race gate, a dealership and garage you walk or drive into | the car stands in grass beside the Beltway; no boards, no gate | cloud owns the start; pieces from me |
| **Sky** | the strongest single thing by day: tall dramatic clouds, a low warm sun, sunset as the default; storm clouds roll in | plain blue sky with flat haze | me: sky textures |
| **Road by day** (A) | pale grey asphalt, crisp long white dashes, painted lane text, concrete barrier with a steel rail on top, big green sign bridges, raised ramps crossing overhead on single piers, trees and towers behind | close now: barrier, rail, gantries and raised roads from the kit are in | cloud places, I model |
| **Chase camera** (A) | low and close: the car is about 25 % of the screen width, eye about roof height; edges of the picture streak at speed | far and high (about 9 % at speed) | cloud |
| **Speed feel** (A, B) | streaking at the screen edges, the road rushing under a low camera, weather and light changing | new jolt on shifts; no edge streaking | cloud |
| **HUD driving** (A) | No Hesi shows two things: gear in a ring with the speed under it, and one icon. Ghost Driver: icon column left, cash, a rev bar | 7.6 % of the screen, flat | cloud |
| **Cabin** (B, C) | full dashboard, a lit cluster, a centre screen with app icons you can click, coloured ambient strips along dash and doors, mirrors that show the road behind | cluster and console work; cabin is black at night, mirrors are grey plates, no ambient strips | cloud |
| **Garage list** (C) | each car card is a studio picture of that car, tier tag, star | the same block car on every card | cloud |
| **Tuning** (C) | three big italic buttons (performance in red, cosmetic in yellow, paint in white), a grid of part icons, stage tiles with a level needed, sliders for the exhaust | present in our own style | cloud |
| **Physics** | slides hold, light contact does not end the run, but bumps upset the car | not compared; ours has no drift mode | cloud |
| **Logic** | combo and points for near misses, crash resets, levels gate parts, monthly boards with prizes | pursuits, ranks, shift score | cloud |

## What this changes in the plan

1. **The lobby matters as much as the highway.** Both the owner and the review open on it. It should be a paved yard
   with the boards standing in it, by day, under a sunset sky. My yard look target (`assets/studio/DevYard.server.luau`)
   is this kind of place; it needs the boards and the gate, and the real start needs to become it.
2. **The sky is missing.** Nothing we have built reads like recording A without those clouds. I will paint three skies
   in Blender (sunset, broken cloud noon, clear night) and upload them as my own textures.
3. **Do not copy the reference's weak points:** night bright enough to read (ours is close now), no bumps in the road
   surface at piece joints, rims that look right.
4. **Cabin extras that the review singles out** and that cost little: ambient strips, a centre screen with two or three
   working apps (radio log, map, plate lookup fit a patrol car better than videos), mirrors that show something.

## Not a copy

Same kind of place, scale, light and density; our own layout, names, signs, cars and police theme.
