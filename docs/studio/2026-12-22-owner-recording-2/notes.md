# The owner's second recording (2026-12-22): the target for the whole game

Source: a 162-second recording the owner uploaded to the cloud session (`2026-12-21 21-44-27.mp4`,
1120 x 700, 30 fps, AAC stereo 48 kHz, 125 MB). Reviewed by the cloud session from one frame every 2 s,
ten full-size frames, loudness per 2 s and spectrograms of each part.

**What it is:** the owner playing **Ghost Driver** (the reference game), a longer session than the first
recording: intro, menu, garage, loading screen, event calendar, the hub on foot, the drive-in
customization bay, cockpit and chase cameras at 145–188 mph through night traffic, a tunnel, the quests
panel. The owner's words: "I want it to look like this. The map, everything. The graphics, the backend,
the front end, everything like this. Note the sounds, looks, everything."

**No frames or audio are committed** (another studio's footage, other players' names, public
repository). Contact sheets, full frames and spectrograms are in the git-ignored
`research/media/owner-recording-2/` (on the owner's computer after the next zip; in the cloud container at
`/home/user/PATROLRIDER/research/media/owner-recording-2/`). Colours below are directions; the capture
crushes blacks and over-saturates.

Take the recipe, the quality bar and the structure. Never take the name, logo, plates, car designs,
UI art, fonts, sounds, building models or map layout. PATROLRIDER stays an original police game.

## Timeline

| Time | On screen |
|---|---|
| 0–17 s | Roblox join screen, then a cinematic intro while loading: slow close-ups of a car (wheels, plate, light signature) in grainy monochrome, "Skip Intro" and a "Loading Game..." spinner bottom right |
| 6 s, 18–34 s | Main menu over a live, softly blurred night scene: a car beside a car-transporter truck, trees, containers. Logo top left, four buttons along the bottom |
| 30 s | Garage panel |
| 36 s | Loading screen: logo centre, "Did you know?" tip, thin green progress bar, status line ("Loading environmental textures...") |
| 42 s | Event panel: a December calendar with 21 day cards (Missed / Buy / claimed), a grand-prize card with a countdown, "Claim today's reward" |
| 48–58 s | Spawned **on foot** in a night hub: big painted parking lot, tall thin street lights, towers with white window grids, a featured car on a turntable with an offsale countdown, a best-lap-times board, a small kiosk |
| 60–83 s | Walks into a drive-in **customization bay** (workshop with lifts, ceiling light grid, cyan neon ring on the floor around the car), tunes the engine (stage tiles), buys a stage with a purchase prompt, "Tuning applied!" |
| 64 s | Engine starts; from here the audio is loud and engine-led |
| 78–90 s | Drives out of the bay, cockpit camera (full dashboard, digital cluster, centre screen, purple ambient light) |
| 90–162 s | Chase camera at 145–188 mph through downtown, under elevated highways, a tunnel; combo points counting; two "Keep your streak" prompts after crashes; the quests panel at 150 s |

## Looks: why it reads as "good"

In order of how much each contributes, judged from the frames:

1. **The cars are real meshes with strong light signatures.** Thin LED tail-light strips, a yellow or
   white daytime-running-light signature at the front, glossy dark paint, proper wheels. A box-built car
   cannot do this; this is the single biggest gap (our Sentinel reads as "a white box with a dark box on
   top"). Needs Blender models (local session, mesh contract v1).
2. **The player's car paints the road with light.** A saturated red pool behind the car covers the bottom
   third of the screen in the chase view (about two car lengths, brightest under the bumper, colour
   around (150, 50, 15)), and a white pool ahead of it. The asphalt texture is strongly visible inside
   both pools. This is what makes the car feel planted and fast.
3. **Warm sodium wash on everything lit.** Roads, barriers, overpass undersides and pillars are a flat
   warm yellow ((80–100, 65–86, 20), lit undersides (91, 91, 57)); there are no black gaps between lamps.
   It looks like a strong warm ambient or tint rather than per-lamp pools: the street-light poles are thin
   and their heads barely show.
4. **Asphalt grain.** High-contrast speckled asphalt, visible at 188 mph, strongest under the car lights.
5. **Window-grid towers.** Downtown towers are simple tall boxes covered in a dense regular grid of white
   lit windows on dark faces, some slanted, some with stepped tops. Cheap geometry, strong result.
6. **Dark navy sky** with faint clouds and stars; dark tree silhouettes break every horizon.
7. **Highway structures:** elevated carriageways on concrete pillars, overpasses crossing overhead,
   concrete median wall with dark green anti-glare panels on top, a tunnel lit teal-green on the walls
   with a warm strip on the ceiling.
8. **Traffic** always in view: same-direction cars with bright red tail lights.
9. **Post-processing:** moderate bloom on lamps and windows, shadows on, mild depth of field and blur in
   the menu scene only.

## Camera

- Chase camera: low and close; the car is about 9 % of the view width at 188 mph and 15–22 % at
  145–179 mph (depends on the camera mode), looking down 10–15°, horizon about a third from the top.
- Cockpit camera: full dashboard, windscreen in the top half.
- Menu: slow cinematic framing of a parked car, depth of field.

## HUD while driving (positions as shares of the game view)

| Element | Where | Details |
|---|---|---|
| Rank bar | top centre, 22–70 % width, 4 % from top | rank badge, "Rank • Lvl 12", tier pill (BEGINNER), thin progress bar with %, "Next: AMATEUR" |
| Score panel | under it, 37–56 % width, 9–19 % height | four cells: combo (9X), speed multiplier (4.7X), timer (00:12), total multiplier pill (blue/purple); a cream points bar ("10,544 PTS"); the last gain in green below ("+3,410 PTS") |
| Action buttons | right edge, one column of six, 34–71 % height | white rounded icon tiles: exit, handbrake, camera, gearbox mode, lights, menu; key printed under each in a magenta pill (SPACE, SHIFT, V, M, L, B) |
| Speedometer | bottom right, 73–99 % width, 88–98 % height | "A/T", segmented horizontal rev bar 0–8 (fills white, red zone at the end), current gear above the bar, speed number + MPH above it, a green vertical meter at the far right |
| Headlight icon | bottom, 65 % width | green when on |
| Nearest player | lower centre, 75 % height | arrow, name, distance (MI / FT) |
| Money | bottom left | amount + "+" button |
| Top left | small round icons | voice chat, settings, region/globe |

One accent colour per meaning: lime/green = go, confirm, money gained; cream/yellow = points;
blue/purple = multiplier and progress; magenta = key hints; red = close, danger. Type: heavy italic
display for titles and buttons, clean sans for numbers. Panels are dark, slightly translucent, thin
outlines, slanted (parallelogram) buttons in menus.

## Menus and screens

- **Main menu:** logo top left; four buttons along the bottom: Settings, Controls, Garage (dark fill,
  thin teal outline, purple or white text) and PLAY (lime fill, black heavy italic text, a car image inside
  the button). Live 3D scene behind, blurred.
- **Loading screen:** black, logo centre, one tip, thin green progress bar, changing status line.
- **Garage:** dark panel, title bar with BACK (red); left: selected car image, name, five green stat bars
  (Power, Acceleration, Top Speed, Weight, Handling), green "SPAWN THIS VEHICLE"; right: brand and type
  filters, search, a grid of car cards (image, name, tags), a "+" card, an ALL tab.
- **Customization bay (in the world):** big "CUSTOMIZATION" text in the scene; slanted category buttons
  (Performance active in green, Cosmetic, Paint & Tint, Saved Builds, Find Builds); right panel per part
  ("ENGINE"): stat bars (Speed ~191 MPH, Power 57 %, Weight 3,739 lbs, Brakes 72 %) and stage tiles (Stock
  OWNED, Stage 1 EQUIPPED in purple, Stage 2/3 with prices, Stage 4 price + pass); "SAVE SETTINGS" /
  "TUNING APPLIED!"; door buttons around the car.
- **Event calendar:** grid of day cards with states, a grand-prize card with countdown.
- **Quests:** Daily / Weekly tabs, reset timer, quest cards with progress and cash + XP rewards, Locked
  state, "Reroll quests" and "Skip & claim all".
- **Streak prompt** after a crash: "KEEP YOUR 37X STREAK" with a paid button and Close.

## Sounds (measured, not listened to)

| Part | What the measurements show | For PATROLRIDER |
|---|---|---|
| Menu (18–36 s) | A music track with a steady beat (a pattern repeating about every 1.6 s), tonal bands around 300 Hz and 500–900 Hz, hi-hat-like transients; UI clicks as short broadband ticks; about −20 dB RMS | Original menu music (or a Roblox-licensed Creator Store track), a click/confirm set |
| Loading (38–40 s) | Near silence (−54 dB) | A soft bed under the loading screen |
| Hub on foot (42–62 s) | A steady narrow band near 800–1,100 Hz with slow modulation, about −22 dB: an ambience or music bed at low level | A hub ambience loop |
| Engine start and idle (64–80 s) | Sudden jump to about −2 dB RMS. Strong harmonic stack with lines about 125 Hz apart (150, 280, 400, 530, 650 Hz...), steady pitch, with a slow amplitude pulse about every 1.4 s (an idle lope / cam rumble) | Idle loop with lope; engine is the loudest sound |
| Driving (84–162 s) | Loud full-spectrum mix near full scale the whole time: engine harmonics in 300–1,400 Hz bending up and down with revs and gear changes, over strong broadband wind and tyre noise; high frequencies drop briefly in some sections (camera or tunnel changes) | Layered RPM loops with on/off-throttle, audible shifts, wind and tyre roar that grow with speed, tunnel reverb; keep headroom (the reference clips) |

## Systems seen (the "backend")

Free-roam multiplayer driving; a points loop while driving (combo, speed multiplier, timer, total
multiplier, streak lost on crash); ranks with tiers and XP; cash; a garage of owned cars with filters;
performance tuning in stages (one gated by a pass) and cosmetic customization in an in-world bay; saved
builds and finding other players' builds; a seasonal event calendar with daily rewards and a grand prize;
daily and weekly quests with reroll; a featured car on a turntable with an offsale countdown; a
best-lap-times board in the hub; a nearest-player tracker; voice chat; races against AI; purchase prompts.

PATROLRIDER equivalents and gaps:

| Reference | PATROLRIDER today | Gap |
|---|---|---|
| Points loop always on screen | Pursuit HUD, radar, dispatch | A patrol score loop while driving (clean stops, verified speeders, pursuit streak) — UI target 10 |
| Ranks + tiers + XP bar | Ranks, career, XP | Top-centre rank bar styling (UI stream) |
| Garage with stat bars | Garage, 14 cars | Card grid + stat bars (UI stream) |
| Performance stages + cosmetics in a bay | 138 cosmetic items, customization menu | Performance stages; an in-world customization bay at headquarters (S stream hub + UI) |
| Saved / shared builds | — | Later |
| Event calendar, featured car rotation | — | Later (live ops) |
| Daily / weekly quests with reroll | Daily challenges (3 per day) | Weekly set, panel (UI stream) |
| Best times board in the hub | Weekly leaderboards | In-world boards at headquarters |
| Nearest-player tracker | Squad dots on the minimap | Nearest squadmate / unit label |
| Paid "keep your streak" | — | Not planned as pay-to-keep (fair-monetization rule); a free alternative if any |

## What this changes for each work stream

- **V (vehicle):** red rear pool and white front pool on the road as the strongest light on screen,
  LED-strip light signatures; camera low and close with the speed-based pull-back; cockpit camera later.
- **L (lighting, roads):** warm sodium wash as a global look (ambient / tint), not lamp pools; asphalt
  grain visible inside the car's light; tunnel teal walls + warm ceiling strip; dark navy sky.
- **S (structures):** window-grid towers as the downtown signature; elevated carriageways and pillars feel;
  headquarters hub with a parking lot, a turntable showcase car and a drive-in customization bay.
- **U (UI):** the HUD layout and colour roles above; menu with four buttons over a blurred live scene;
  loading screen; garage cards with stat bars; slanted category buttons; quests panel.
- **D (dressing):** a car transporter, containers, kiosks, boards in the hub; dark tree silhouettes; traffic
  density.
- **Audio:** see the sounds table (new stream).
- **Local session:** car meshes with LED light strips are the top priority; an asphalt grain texture and a
  window-grid facade texture (uploads approved); a Roblox-licensed menu track can be picked from the
  Creator Store.
