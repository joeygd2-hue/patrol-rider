# The owner's recording of 2026-12-21: what it is and what it shows

Source: `C:\Users\Geodi\Videos\2026-12-21 12-39-37.mp4` on the owner's computer. 101 seconds, 1120 x 700,
30 fps, 78 MB. Reviewed by the local session from one frame per second (102 frames).

## Read this first

**This is not a recording of PATROLRIDER.** It is the owner playing **Ghost Driver**, one of the two
reference games (logo on the menu and loading screen). The owner sent it with the words "Here's the game".
Treat it as the quality bar and feature reference the owner has in mind, not as a bug report on our build.
So there is no build number, no Output and nothing of ours to judge in it.

**No frames are committed.** They are another studio's game footage and show other players' names, and
this repository is public. That is the same rule the project already follows for `research/media/`.
The frames exist on the owner's computer only, in the git-ignored folder
`research/media/owner-recording/`: 34 frames (one every 3 s, 1120 x 700) and 4 contact sheets
(`sheet1.jpg` to `sheet4.jpg`). If you want to see them, the owner can drop the four contact sheets into
your chat. Everything below is written so you can work without them.

Capture caveats: the recording has a black strip on the right and bottom (the game fills about
1027 x 680 of the frame), and the colours look crushed and over-saturated compared with a normal Roblox
client. Treat every colour below as a direction, not a value to copy.

## Timeline

| Time | What is on screen |
|---|---|
| 0 to 17 s | Intro cinematic while the game loads: close-ups of a car (plate, headlight signature, rear), sky, a top-down parking shot. "Skip Intro" and a "Loading Game" spinner bottom right |
| 18 to 34 s | Main menu over a live 3D scene (car at night beside a transporter truck, trees, props). Four buttons along the bottom: Settings, Controls, Garage, Play. Play is the only coloured one |
| 24 s, 33 s | Garage panel: owned-car cards with thumbnails, brand and type filters, search, five stat bars (Power, Acceleration, Top Speed, Weight, Handling), one green "Spawn this vehicle" button |
| 30 s | Settings: tabs Weather, Graphic, Sound, Controls, Game, Stats. The Game tab is a plain list of toggles (speed unit, traffic on/off, roadside police on/off, hide UI, lock vehicle, passengers, and so on). Hovering a row explains it on the right |
| 36 to 40 s | Loading screen: logo, one "Did you know?" tip, a thin progress bar, a status line that changes ("Warming up tires...", "Almost ready to race...") |
| 42 to 58 s | Spawn in a hub at night, already sitting in the car. Dealership, a drive-in customization bay, a featured car on a turntable with a countdown label, leaderboard boards, other players' cars |
| 51 to 57 s | Drives into the customization bay. Menu: Performance, Cosmetic, Paint and Tint, Saved Builds, Find Builds. Cosmetic grid: tires, rims, body modifications, interior accessories, license plates, window decals, horn, and more. One green Save button |
| 59 to 64 s | Leaves the hub straight onto the highway. Chase camera |
| 64 to 80 s | Cockpit camera at 115 to 205 mph through traffic. A combo panel counts up |
| 81 s | Crash. A "Keep your 38X streak" prompt with two buttons |
| 84 to 95 s | Chase camera again on an elevated highway through downtown |
| 96 s | Quests panel: weekly and daily tabs, reset timer, rewards in cash and XP, reroll and skip buttons |
| 99 s | Back to driving |

Time from pressing Play to driving on the highway: about 25 seconds, including the loading screen.

## What makes it look good (night)

Colours are averages of 24 x 24 pixel patches from the frames. See the caveat above.

| Element | Observation | Sampled colour |
|---|---|---|
| Sky | Near-black navy with stars and a few faint clouds. No bright band at the horizon | (5 to 11, 13 to 18, 25 to 30) |
| Road lighting | The whole carriageway is washed in warm sodium light. It is a continuous lit surface, not separate pools with black between them | lit asphalt (80 to 100, 65 to 86, 19); near the car's own headlights (147, 128, 50) |
| Own tail lights | A large red glow on the road behind the car, about two car lengths long. It is the strongest colour on screen and makes the car feel planted | (153, 54 to 68, 14 to 18) |
| Own headlights | White cone on the road ahead, clearly visible over the sodium wash. A green headlight icon sits in the HUD |  |
| Buildings | Dark faces with a dense, regular grid of small white lit windows covering whole facades. Towers of different heights, some slanted. Never plain boxes, never a single glowing band | window field average (72, 73, 77); dark face (17, 17, 19) |
| Trees | Real leafy tree shapes along the road and around the hub, almost black at night. They break every horizon line |  |
| Road surface | Strong grain in the asphalt, visible even at speed. Long thick dashed lane lines, solid edge lines |  |
| Barriers | Concrete median wall with regular dark green posts or panels on top. Mesh fence and a retaining wall on the other side. A tiled wall in the cutting at 63 to 64 s |  |
| Structures | Elevated sections, overpasses with lit undersides, bridge pillars, sign gantries | lit underside (91, 91, 57) |
| Traffic | Same-direction cars with bright red tail lights, spaced so there is always one or two in view |  |
| Hub | Buildings with lit interiors, glass fronts, neon floor lines in the customization bay, a turntable car, props (snow piles, boards). Everything is lit |  |

## Camera and speed

| Measure | Value |
|---|---|
| Chase camera, car width as a share of the view | about 35 % at a standstill, 14 % at 55 mph, 9 % at 154 to 163 mph. The camera pulls far back and widens as speed rises |
| Chase camera pitch | Looks down on the car by roughly 15 to 20 degrees. Horizon about one third from the top |
| Cockpit camera | Full dashboard: wheel, digital cluster with live speed and gear, a centre screen, coloured ambient strips. The character's arms are on the wheel. The windscreen takes the top 55 % of the view |
| Speed readings in the recording | 55 mph at 61 s, 98 at 63 s, 115 at 64 s, 150 at 66 s, 171 at 69 s, 190 at 72 s, 205 at 78 s. So 55 to 205 mph in about 17 s, reaching 8th gear |
| Speed feel | Fast grain streaming under the car, lamp posts and barrier posts flicking past, traffic closing quickly |

## HUD layout while driving

Positions are shares of the game view (width, height).

| Element | Where | Content |
|---|---|---|
| Rank bar | Top centre, 24 % to 70 % of the width, 4 % from the top | Rank icon, "Lvl 11", current tier in a pill, progress bar with percent, "Next: tier name" |
| Combo panel | Under the rank bar, centre, 10 % to 20 % from the top | Four small cells (combo count, speed multiplier, timer, total multiplier), a wide points bar, and the last gain below it ("+7,971 PTS"). It appears only while a run is active |
| Action buttons | Right edge, one column of six, 35 % to 73 % down | Exit, handbrake, camera, gearbox mode, lights, menu. Each has an icon and its key printed under it (Space, Shift, V, M, L, B) |
| Speedometer | Bottom right, 72 % to 99 % of the width | A horizontal rev bar numbered 0 to 8, gear above it, big speed number with the unit, two thin vertical gauges at the far right |
| Cash | Bottom left | Amount with a plus button |
| Nearest player | Lower centre | Arrow, player name and distance in miles |
| Door icons | Around the car when parked | Four small buttons to open doors |

The HUD is small, sits on the edges, and uses one accent colour per meaning (green for go and confirm,
yellow for points, blue for progress, red for close).

## Structure worth matching

1. A cinematic or at least a styled loading screen with a tip and a changing status line, instead of a
   blank wait.
2. A main menu over a live, lit 3D scene of the car. Four choices at most.
3. A garage with car cards and stat bars that make cars comparable at a glance.
4. Spawning directly in the car, in a small dressed hub, with the highway seconds away.
5. A drive-in customization bay as a place in the world, not only a menu.
6. A score loop that is always visible while driving (combo, multiplier, points).
7. Short-term goals one click away (daily and weekly quests with a timer).
8. A plain settings list with a hover explanation for every row.

## Where our build stands against this

Based on the first run at `f6645ac` (`docs/studio/2026-12-21-first-run.md`). Track A and the UI have
landed on `main` since then and are **not yet verified in the engine**, so the right-hand column is a
checklist for the next test, not a verdict.

| Reference | Our first run | To check on current `main` |
|---|---|---|
| Road fully washed in sodium light | One small pool every 180 studs, black between | Do the 48 nearest lights give a continuous lit road at driving height? |
| Large red tail-light glow on the road | No car | Does the patrol car throw a visible red glow behind it and a white cone ahead? |
| Facades covered in window grids | Boxes with one neon band | Do lit window cells cover enough of each tower? The reference lights most of a facade |
| Trees everywhere | None | 1,957 trees: are they visible from the car at night as silhouettes? |
| Black navy sky, no horizon band | Bright blue stripe at night | Is the stripe gone? |
| Car is 9 % of the view at 160 mph | No car | Chase camera distance and FOV at speed |
| 55 to 205 mph in 17 s | No car | Acceleration of the top cars. Our fiction is patrol cars, so slower is fine, but pursuit cars need this kind of pull |
| Menu to driving in 25 s | Spawn on foot, no menu | Time from Play to driving |
| HUD on the edges, key printed under each button | No HUD | HUD density and whether keys are shown |

## What to take and what not to take

Take: the lighting recipe (dark sky, sodium-washed road, strong vehicle light on the road), the density
(windows, trees, barriers, structures), the camera behaviour, the menu-to-driving flow, and the idea of an
always-visible score loop. For us that loop is patrol work: Resolve, pursuit level, arrest progress.

Do not take: the name, logo, plates, car designs (they imitate real cars), UI artwork, fonts, building
models, sound, or the layout of that map. PATROLRIDER stays an original police game with its own cars,
city and interface.

## Ten targets for PATROLRIDER from this recording

1. At night the road surface is readable everywhere in view, with no black gaps between lamps.
2. The player's car puts red light on the road behind it and white light ahead of it.
3. No bright band at the night horizon. Sky near (10, 15, 28).
4. Most of each downtown facade shows lit window cells, in a regular grid.
5. A tree, post, barrier panel or structure passes the camera at least every second at highway speed.
6. Asphalt grain is visible from the chase camera.
7. The chase camera widens with speed until the car is about a tenth of the view width at top speed.
8. From pressing Play to driving takes under 30 seconds and never shows a blank screen.
9. The player spawns in the car, in a lit hub, facing the exit to the highway.
10. A patrol score or status readout is on screen the whole time the car is moving.
