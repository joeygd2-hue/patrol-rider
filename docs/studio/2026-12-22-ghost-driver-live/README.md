# Ghost Driver, measured from a live drive (2026-12-22, second local session)

Source: the owner's own drive, recorded on their computer: 7 min 30 s, 1680 x 1050, 60 fps. The highway part
is about 6 minutes at night. `t=72` means 72 seconds into that recording.

**Nothing from the other game is in this repository.** The recording and frames stay on the owner's computer.
This file is numbers and words only. Take the scale, the recipe and the lessons. Never take the name, logo,
car designs, plates, building models, textures, sounds, UI art or map layout.

## How the numbers were made

| Step | Detail |
|---|---|
| Ruler | The player car, a stand-in for the BMW M3 (G80): 1.903 m wide, 1.433 m high, 4.794 m long ([BMW press kit](https://press.bmwgroup.com/global/article/attachment/T0316649EN/476823)). Assumes the game models it at real size |
| Scale | 1 stud = 0.28 m, so the car is 6.8 studs wide |
| Method | Pixels compared with the car on the same screen row as its rear tyres |
| Cross-check | Tunnel lights pass about 10 times a second at 141 mph. That distance matches the one from perspective within about 10 %, so the game's mph and its car size agree |
| Error | High = about 10 %. Medium = about 15 to 20 %. Low = treat as a direction only |

"cw" = car widths.

## 1. Measurements

### Road

| Item | cw | Metres | Studs | From | Sure? |
|---|---|---|---|---|---|
| Lane width, open road | 1.8 to 1.9 | 3.4 to 3.6 | 12 to 13 | t=60, 99, 138, 258 | High |
| Lane width, tunnel | 1.9 | 3.6 | 13 | t=90 | High |
| Lanes each way | | 3 | | t=60, 138, 168, 258 | High for the parts driven |
| Outer (left) shoulder, line to kerb or wall | 0.8 to 1.6 | 1.5 to 3.0 | 5.5 to 11 | t=138, 258 | Medium, it varies |
| Median (right) shoulder, line to barrier | 0.3 to 0.7 | 0.7 to 1.3 | 2.5 to 4.5 | t=138, 258 | Medium |
| Lane dash length | 4.5 to 5.5 | 8 to 10 | 30 to 37 | t=72, 114 | Medium |
| Gap between dashes | | not measured | | | |

### Walls

| Item | cw | Metres | Studs | From | Sure? |
|---|---|---|---|---|---|
| Median concrete barrier | 0.45 to 0.55 | 0.85 to 1.0 | 3 to 3.6 | t=72, 138 | High |
| Green anti-glare paddles on top of it | 0.3 | 0.5 to 0.6 | about 2 | t=138 | Medium |
| Noise wall, total height | 1.3 | 2.4 to 2.5 | 8.5 to 9 | t=72, 321 | High |
| Its solid concrete foot | 0.4 | 0.75 | 2.7 | t=321 | Medium |
| Outer edge without a noise wall | | W-beam guardrail on a low kerb | | t=99, 138 | Seen, not measured |

### Lamps, signs, overpasses

| Item | cw | Metres | Studs | From | Sure? |
|---|---|---|---|---|---|
| Lamp post height | 7.5 to 9.5 | about 16 (14 to 18) | about 57 (50 to 64) | t=138 | Medium |
| Distance between lamps, same side | 13 | about 25 | about 90 | t=109 to 112, average of 6 gaps | Medium |
| Gantry frame: height of the beam | 2.9 | about 5.5 (5 to 6.5) | about 20 | t=60.6 | Low to medium |
| Gantry frame: width, post to post | 8 | about 15 | about 54 | t=60.6 | Low, taken from the road width |
| Green sign panel size | | not measured | | seen for one frame, t=62 | |
| Overpass, underside above the road | 2.8 | about 5.4 | about 19 | t=58.2 | Medium |

### Tunnels

| Item | cw | Metres | Studs | From | Sure? |
|---|---|---|---|---|---|
| Width, wall to wall | 7.2 | 13.6 | 49 | t=90 | High |
| Vertical wall height | 2.1 | 3.9 | 14 | t=90 | Medium |
| Height at the light strips | 2.7 | about 5.1 | about 18 | t=90 | Medium |
| Light spacing, start to start | 3.5 | about 6.5 | about 23 | t=90 to 90.5 | High |
| Length of one light | 1.8 | about 3.5 | about 12.5 | t=90 | Medium |
| Longest tunnel driven | | about 2,800 | about 10,000 | t=149 to 208 | Medium |
| Two short tunnels | | about 280 and 370 | about 1,000 and 1,300 | t=85, t=293 | Low |

### Not measured

| Item | Why |
|---|---|
| Bridge towers, deck height, crossing time | No large bridge appeared in the drive |
| Loop length | No full lap at a steady speed. The drive covered about 17.4 km (62,000 studs) at an average of 105 mph and I could not confirm a repeat |
| Daytime look | The whole drive was at night |
| Dealership, garage and settings menus | Not opened. The two earlier recordings cover them |

## 2. Camera

| State | Car width, % of screen |
|---|---|
| Parked or crawling | 23 |
| 29 to 38 mph | 13 to 14 |
| 66 mph | 10 |
| 92 to 120 mph | 10 |
| 145 mph | 10 |
| 163 to 190 mph | 10 |
| Heavy hit or full braking from high speed | jumps to about 20 |
| Second, nearer chase view (t=71 to 75) | 16 to 17 at any speed |

| Finding | Detail |
|---|---|
| The pull-back happens early | It is finished by about 65 mph. From there to 190 mph the car stays the same size |
| Horizon | About 42 % down from the top of the screen |
| Car position | Centred, with its rear about 55 to 60 % down the screen |
| Pitch | About 7 degrees down |
| Field of view | Close to 70 degrees vertical at 139 mph, worked out from the tunnel lights. Medium sure |
| Views seen | Far chase, near chase, cockpit, close dash view. Bonnet view passes by while switching |

This corrects the first recording's note, which read the car shrinking all the way to 9 % at 160 mph.

## 3. Against PATROLRIDER today

Ours is read from `WorldConfig.luau` and `VehicleLooks.luau` on `main`. All in studs.

| Item | Ghost Driver | Ours | Suggestion |
|---|---|---|---|
| Lane width | 12 to 13 | 12 | Keep |
| Lanes each way | 3 | 4 | Our choice. Four feels wider and slower at the same speed |
| Median barrier | 3 to 3.6 | 3.5 | Keep |
| Lamp post height | about 57 | 33.5 | **Biggest gap.** Try 45 to 55 and compare on screen |
| Sign or beam clearance | about 20 | 19 | Keep |
| Tunnel light spacing | about 23 | 9 | Ours flickers 2.5 times as often. Try 18 to 23 with longer lights |
| Tunnel light length | about 12.5 | 6 | Try 10 to 12 |
| Chase camera above 65 mph | constant size, FOV near 70 | keeps pulling back, FOV 76 to 90 | Test a flatter curve as an option |

## 4. Physics and driving feel

I judged this from video and the speedometer. I did not drive it, so "feel" is an inference.

| Speed run | Time |
|---|---|
| 3 to 101 mph, with wheelspin | about 5 s (t=295 to 300) |
| 38 to 177 mph | about 13 s (t=48 to 61) |
| 74 to 180 mph | about 9 s (t=318 to 327) |
| Highest speed seen | about 200 mph (t=43) |

The car's upgrades are unknown, so these are not stock figures.

**Good**

| What | Why it works |
|---|---|
| Speed comes back fast | After a hit the car is at 100 mph again in about 4 s, so a mistake costs little time |
| The car stays straight after a hit | At t=62 it went from 185 to 38 mph in about half a second and kept its lane. No spin, no flip |
| Gears are readable | Eight gears, shown with a rev bar that turns red at the limit |
| Assists are switchable | A quick wheel holds TCS, ABS, transmission and windows (t=103) |
| Effects tell you what the tyres do | Smoke, skid marks and sparks along walls |

**Bad**

| What | Why it hurts |
|---|---|
| Hits kill almost all speed | Speed fell by more than 45 mph in one second 39 times in six minutes. Some of that is braking, many are hits |
| Collisions have no weight | The car stops as if on a brake. Little sideways push, little body movement |
| No visible damage | The car looked the same after many hits |
| Camera lurch | On a hit the car doubles in size on screen, and the road ahead is hidden for a moment |
| Traffic stays parked at odd angles | Cars are seen sideways across lanes after contact |

**For ours:** keep the quick recovery and the straight line after a hit. Scale the speed loss by angle, so a side
scrape costs 5 to 15 % and only a square rear hit costs most of the speed. Cap the camera lurch.

## 5. Models

**Good**

| What | Detail |
|---|---|
| Player car | Correct proportions, clean body lines, thin LED light shapes, quad exhausts, readable plate. It is recognisable even as a silhouette |
| Cockpit | Full wheel, paddles, stitched rim, live digital cluster, centre screen, purple ambient strips. The best model in the game |
| Traffic | Several real-looking shapes with working lights. Good enough at speed |
| Road furniture | Barrier, paddles, guardrail, noise wall panels, gantries and piers all read at a glance |
| Skyline | Few tower types, but varied in height, angle and window pattern |

**Bad**

| What | Detail |
|---|---|
| Arms in cockpit view | Big plain blocks. They cover both lower corners and clash with the detailed dashboard |
| Tower facades | Flat window textures. Up close they are blurry and shimmer (t=60, left side) |
| Low houses behind the road | Stretched, smeared textures (t=62, t=114) |
| Barrier surface | The concrete grain is far too large, close to leather |
| Trees | Solid black shapes with no light on them |
| Empty gantry | One frame spans the road with no sign on it (t=60.6) |
| Real brands | The cars copy real ones closely. We must not |

## 6. Graphics

**Good**

| What | Detail |
|---|---|
| One lighting idea | Olive-yellow lamp light on the road, near-black everything else. It hides the simple models |
| Light follows the player | A red pool behind the car and a white one ahead are the strongest things on screen |
| Tunnels | Teal tile band, dark ribs, two lines of cream lights that meet at the end. The best speed cue in the game |
| Sky | Dark navy, faint stars and warm broken cloud. No bright band at the horizon |
| Motion | Large road grain, posts, paddles and lights streaming past |

**Bad**

| What | Detail |
|---|---|
| Road grain too coarse | It looks like leather, most of all inside the red pool |
| Uneven lamp light | Some stretches drop to near black between lit ones (t=246, t=384 to 393) |
| Black car on black road | The player car becomes a flat shape with two red lines |
| Light edges | Headlights cut a hard-edged patch on walls (t=258, t=321) |
| Red pool too strong | At times it covers the bottom third of the screen and hides lane lines |
| Pursuit tint | Red and blue washes cover about a quarter of each side |

## 7. Sound

Measured from the recording's sound track. **I cannot hear it**, so this is level and pitch only. The track also
holds any other sound playing on the computer and the microphone.

| Where | Average level | Average pitch (spectral centre) |
|---|---|---|
| Lot, quiet moment | -28 dB | 120 Hz |
| Chase view, open road | -6 dB | 590 Hz |
| Chase view, tunnel | -5 dB | 510 Hz |
| Cockpit, open road | -5 dB | 250 Hz |
| Cockpit, tunnel | -4 dB | 350 Hz |

| | Finding |
|---|---|
| Good | The cockpit is clearly muffled: the pitch centre drops by more than half against the chase view |
| Good | Engine tone follows the revs. Its strongest tone sits near 240 to 300 Hz at 5,000 to 6,000 rpm, which fits a six-cylinder engine |
| Good | Tunnels sound different from open road in both views |
| Bad | It is loud all the time. Peaks hit the maximum in nearly every second of driving, so hits and sirens have no room to stand out |
| Bad | Almost no quiet moments on the highway |

Not judged: how good the samples sound, the siren, tyre and wind layers, music.

**For ours:** leave 6 dB or more of headroom above the engine, duck the engine briefly for hits and radio calls, and
low-pass the outside sound in cockpit view.

## 8. UI

| Element | Place | Share of screen |
|---|---|---|
| Rank bar | Top centre | about 2 % |
| Score panel: combo, speed, timer, multiplier, points | Under it | about 2 % |
| Left icons, Garage, Shop, Quests, cash | Left edge | about 2.5 % |
| Six key buttons | Right edge | about 1.5 % |
| Speed, gear, rev bar, pedals | Bottom right | about 2.5 % |
| Nearest player and distance | Lower centre | under 1 % |
| **Normal driving, total** | | **about 11 %** |
| Pursuit panel and cash counter | Top right, rank bar goes away | plus about 2 % |

**Good:** information sits on the edges, each button shows its key, the score panel changes colour with the
multiplier and turns red on a crash, and the pursuit panel uses one Safe to Busted bar that needs no explaining.

**Bad**

| What | Detail |
|---|---|
| Speed is thin and small | The most important number is one of the weakest on screen |
| Nearest-player label | Sits in the middle of the road, right behind the car |
| Shop, Garage and Quests stay up at 190 mph | Colourful buttons that cannot help while driving |
| "Crashed N cars" banner | Stays on screen for minutes during a pursuit |
| Mixed styles | Glossy cartoon shop icons beside thin racing gauges |
| Cockpit view | The full HUD repeats what the dashboard already shows |
| "Busted" screen | Clear, but "Save cash" is the only obvious choice and what it does is not explained |

## 9. Player experience

| Moment | What happens |
|---|---|
| Lot to highway | Seconds. The lot joins the road directly. The car went from the lot at 16 mph to 78 mph on the ramp in 3 s |
| Near misses | Points jump, the multiplier climbs, the panel glows. This is the core loop and it is strong |
| Crash | Combo and multiplier drop to zero at once. A paid-looking "Keep your streak" prompt follows a big one (t=330) |
| Pursuit | Starts on its own for speeding ("You were caught speeding", t=171). Heat rises from one to three stars. Lasted about 4 minutes |
| Arrest | Slow to a stop near police and the bar fills. Short scene, result screen, then back in the lot (t=408 to 417) |

**Good:** always one goal in view, no waiting, risk and reward explained by the score alone, pursuits begin
without a menu.

**Bad**

| What | Detail |
|---|---|
| One hit resets everything | Harsh when traffic is hard to read in the dark |
| Police are weak | They fall behind, sit sideways in lanes and act like more traffic |
| Pursuit adds little to do | The same driving with a tint and a bar |
| Pay to keep a streak | Do not copy |

**The opening for PATROLRIDER:** police are the weakest part of this game and the whole of ours. Pursuit cars that
hold formation, box in, call out and use the road well would beat it where it is thinnest.

## 10. Spawn lot and traffic

| Item | Detail |
|---|---|
| Lot buildings | One dark steel dealership with three drive-in bays for customization, player-claimed garages with name signs, an AFK area with vending machines |
| Lot props | Covered cars under red cloth with a countdown, a car on a turntable, leaderboards, snow piles, paved islands |
| Lot size | Several hundred metres long. Not measured |
| Way out | A two-way road through the lot leads to a walled ramp and onto the highway |
| Traffic | Usually one to three cars ahead in view, in all three lanes, all same direction on our side |
| Traffic speed | Far below the player's. Not measured |
| Oncoming side | Mostly empty in the frames checked |

## 11. Keep and avoid

| Keep (as an idea, built our own way) | Avoid |
|---|---|
| Real-size lanes and barriers | Coarse leather-like asphalt and concrete |
| Tall lamps, closely spaced | Black stretches between lamps |
| Long tunnel lights with clear gaps | Block arms in the cockpit |
| Camera that settles by 65 mph | Camera lurch on hits |
| Fast recovery after a hit | One hit that takes all speed |
| Muffled cockpit sound | Sound at full level all the time |
| One bar for pursuit pressure | Menu buttons and banners over the road |
| Drive-in bays in a lit lot | Paying to keep a streak |

## 12. Against a real highway

Ghost Driver puts the median on the driver's right, so its traffic keeps left, as in Japan. The real figures
here are from the US, so compare the outer and median shoulders, not left and right. Japanese standards were
not checked.

| Item | Ghost Driver | Real US figure | Real, in studs | Source |
|---|---|---|---|---|
| Lane | 3.4 to 3.6 m | 3.66 m (12 ft) | 13.1 | S11 |
| Outer shoulder | 1.5 to 3.0 m | 3.0 m (10 ft), 3.7 m with many trucks | 10.9 to 13.1 | S12 |
| Median shoulder | 0.7 to 1.3 m | 1.2 m (4 ft), 3.0 m with six or more lanes | 4.4 or 10.9 | S12 |
| Concrete barrier | 0.85 to 1.0 m | 0.81 or 1.07 m (32 or 42 in) | 2.9 or 3.8 | S1, S6 |
| Noise wall | 2.4 to 2.5 m | 4.1 m average (13.6 ft) | 14.8 | S7 |
| Lamp height | about 16 m | 12.2 or 15.2 m (Texas, 40 or 50 ft) | 43.5 or 54.4 | S2 |
| Lamp spacing | about 25 m | 67 to 82 m (Texas LED, 220 to 270 ft) | 240 to 294 | S2 |
| Sign clearance | about 5.5 m (bare beam) | 5.2 m (17 ft) | 18.5 | S8 |
| Overpass clearance | about 5.4 m | 4.9 m (16 ft) | 17.4 | S13 |

## 13. How to build our own versions

Rules for all of these: draw our own outlines, use photos of real objects for general proportions only, and
never trace or import another game's or car maker's design. Numbers marked (T) are targets chosen for this
project, not published standards. **None of this was tested in Studio.**

### Roblox limits

| Item | Value | Source |
|---|---|---|
| One mesh | 20,000 triangles, one material | R2, R5 |
| Automatic mesh detail | High under 250 studs, medium to 500, low beyond | R7 |
| Cheapest collision shapes | Box, then Hull | R8 |
| Draw calls | Same mesh with the same texture is drawn together. Many decals are costly | R9 |
| Light range | 120 studs at most | R3 |
| Textures | 4096 now works in live games, but the spec page still also says 1024. Keep 1024 as the budget | R1, R2 |

### Road and structures

| Build | Steps | Numbers | Watch out for |
|---|---|---|---|
| Asphalt and paint | 1. Tile one fine-grained asphalt. 2. Add a larger, faint layer so repeats do not line up. 3. Add thin meshes for tar seams, patches and darker wheel tracks. 4. Paint on top | US dash 10.9 studs, gap 32.7 (S5). Patch under 50 triangles (T) | Layers at one height flicker (A1) |
| Barrier | 1. Draw the true cross-section. 2. Sweep it 25 studs. 3. Bevel the top edges and add Blender's Weighted Normal modifier (B1). 4. Make clean, stained and chipped versions on one trim sheet, a texture of reusable strips (A2) | F-shape slope breaks at 0.91 studs, Jersey at 1.18 (S1). Under 300 triangles (T) | Bevels can make long thin triangles, which draw slowly (A3) |
| Guardrail and noise wall | Repeat one post and one panel mesh | Rail top 2.8 studs, posts every 6.8 (S4) | A single flat wall gives no sense of speed |
| Lamps | 1. One tall pole mesh. 2. Real lights near the camera only. 3. Far away, a glowing lens and a soft light image on the road. 4. Fade between them | Pole 45 to 55 studs, under 900 triangles (T) | The light images add draw cost. Test on a phone |
| Sign gantry | 1. Write the text. 2. Size the panel around it, the order the US sign manual requires (S3). 3. Full truss near, flat strips far | Place names 1.45 studs high, border 0.18 (S3) | Squeezed text on a fixed panel looks fake |
| Tunnel | 1. Sweep the wall section. 2. Repeat lights, fans, cabinets, exit doors. 3. Dirty the wall bottoms. 4. Brighten the entrance | Clearance 17.4 studs, exits at most 714 apart (S9) | Nothing may hang inside the clearance box (S9) |
| Large bridge | 1. Main cable as a parabola. 2. Turn it into a 6-sided tube. 3. Even hangers. 4. One repeated deck bay. 5. Tower lights and red beacons | Golden Gate: span 1,280 m, towers 152 m over the road, hangers every 54 studs (S10) | True-size hangers vanish far away, so thicken them |
| Skyline | 1. Near: floors with real depth. 2. Middle: box with a window atlas. 3. Far: silhouette with a glow mask (R13). 4. Vary heights and tops | 500, 300 and 50 triangles (T) | A different texture per tower stops them being drawn together (R9) |

### Cars

| Build | Steps | Numbers | Watch out for |
|---|---|---|---|
| Body | 1. Block out length, wheelbase and wheels at real size. 2. Wheel arches first, panel cuts last (A4). 3. Crease hard edges before subdividing (A5). 4. Model the panel gaps and bevels, since faked bevels spoil reflections (A6) | 40,000 to 55,000 triangles over several meshes (project budget) | Check reflections with a striped material before texturing |
| Lamps | Layers: housing, reflector, light strip, clear lens (A5, A6) | Our own light shape for each car | The light shape is what players see most at night |
| Wheels | Round outer edge, thin tread and badge pieces on top (A7) | About 36 outer segments for a 16 in wheel (A6) | Every triangle counts four times |
| Cabin | 1. Model what the driver camera sees. 2. Bake seats and vents from a detailed version (A6). 3. Simple cabin for other players' cars. 4. **Shaped arms and hands, or hide them** | 10,000 to 15,000 near, 2,000 far (T) | A full cabin loaded for every car |
| Traffic | 1. One shared atlas, tint per car. 2. Keep the detail at the rear. 3. One mesh and one material far away (A9) | 4,000 to 8,000 near, 1,200 middle, 300 far (T) | Visible swaps |

### Sound and feel

| Build | Steps | Numbers | Watch out for |
|---|---|---|---|
| Engine | 1. Order loops by real rpm. 2. Separate on-throttle and off-throttle sets. 3. Crossfade by rpm, then by load (A10). 4. Lower the engine at high speed so wind and passing objects lead (A11) | Engine down 3 to 6 dB near top speed (T) | One loop stretched too far sounds hollow (A10) |
| Car physics | 1. One ray per wheel. 2. Spring and damper. 3. Tyre force limited by load. 4. Shift load when braking and accelerating (A12) | Example tyre grips best near 3 degrees of slip (A12) | The player must own the car's physics or input lags (R15) |

## 14. Suggested order for our game

| # | Change | Why |
|---|---|---|
| 1 | Taller lamps, 45 to 55 studs | Biggest scale gap. Both Ghost Driver and real poles are far taller than 33.5 |
| 2 | Tunnel lights longer and further apart | Ours pass 2.5 times as often as theirs |
| 3 | Finer asphalt with seams, patches and wheel tracks | Beats their weakest texture |
| 4 | Thinner sign border, 0.4 to about 0.2 studs | Small edit, closer to real signs |
| 5 | Guardrail top 2.6 to 2.8, posts closer | Small edit, better speed cue. Closer posts cost more parts |
| 6 | Far versions of cars, gantries and towers | Room for more detail near the camera |

For the owner to decide: whether new car bodies may be fitted closely to photos of real cars. The safer rule for
original models is proportions only, with our own lamps, grille and outline.

## 15. Sources

Read on 2026-12-22. Some US road pages were read from Internet Archive copies. A2 was read as a summary only.

| ID | Link |
|---|---|
| R1 | https://devforum.roblox.com/t/4k-texture-rendering/4316229 |
| R2 | https://create.roblox.com/docs/art/modeling/texture-specifications |
| R3 | https://devforum.roblox.com/t/extended-light-ranges-doubling-the-limit-to-120/3954367 |
| R5 | https://create.roblox.com/docs/art/modeling/specifications |
| R7 | https://create.roblox.com/docs/parts/meshes |
| R8 | https://create.roblox.com/docs/workspace/collisions |
| R9 | https://create.roblox.com/docs/performance-optimization/improve |
| R13 | https://create.roblox.com/docs/art/modeling/surface-appearance |
| R15 | https://create.roblox.com/docs/physics/network-ownership |
| S1 | http://safety.fhwa.dot.gov/roadway_dept/policy_guide/road_hardware/ctrmeasures/concrete_barriers/ |
| S2 | https://www.txdot.gov/manuals/trf/hwi/lighting_design_and_layout/spacing_of_light_poles-i1004652.html |
| S3 | https://mutcd.fhwa.dot.gov/pdfs/11th_Edition/Chapter2e.pdf |
| S4 | https://highways.dot.gov/sites/fhwa.dot.gov/files/2022-08/b230a.pdf |
| S5 | https://mutcd.fhwa.dot.gov/pdfs/11th_Edition/part3.pdf |
| S6 | https://highways.dot.gov/safety/rwd/reduce-crash-severity/hardware-eligibility-letters/safety-eligibility-letter-b-41a |
| S7 | https://www.fhwa.dot.gov/environment/noise/noise_barriers/inventory/graphs/graph06.cfm |
| S8 | https://mutcd.fhwa.dot.gov/pdfs/11th_Edition/Chapter2a.pdf |
| S9 | https://www.fhwa.dot.gov/bridge/tunnel/pubs/nhi09010/tunnel_manual.pdf |
| S10 | https://www.goldengate.org/bridge/history-research/statistics-data/design-construction-stats/ |
| S11 | https://safety.fhwa.dot.gov/geometric/pubs/mitigationstrategies/chapter3/3_lanewidth.cfm |
| S12 | https://safety.fhwa.dot.gov/geometric/pubs/mitigationstrategies/chapter3/3_shoulderwidth.cfm |
| S13 | https://safety.fhwa.dot.gov/geometric/pubs/mitigationstrategies/chapter3/3_verticalclearance.cfm |
| A1 | https://documentation.beamng.com/modding/levels/level_creation/section3/ |
| A2 | https://gdcvault.com/play/1022323/The-Ultimate-Trim-Texturing-Techniques |
| A3 | https://wiki.polycount.com/wiki/Face_weighted_normals |
| A4 | https://80.lv/articles/modeling-vehicles-for-aaa-games/ |
| A5 | https://80.lv/articles/creating-toyota-starlet-in-maya-substance-3d-painter-unity/ |
| A6 | https://documentation.beamng.com/modding/vehicle/vehicle-art/modeling/ |
| A7 | https://80.lv/articles/creating-a-game-ready-peugeot-403-using-unreal-engine-substance-3d |
| A9 | https://developer.microsoft.com/en-us/games/articles/2025/12/level-of-detail-vehicle-models-simplygon/ |
| A10 | https://www.audiokinetic.com/en/blog/loop-based-car-engine-design-with-wwise-part-2/ |
| A11 | https://80.lv/articles/a-deep-dive-into-need-for-speed-unbound-s-sound-design |
| A12 | https://rsms.me/etc/car-physics/ |
| B1 | https://docs.blender.org/manual/en/latest/modeling/modifiers/normals/weighted_normal.html |

## 16. Earlier notes this adds to

- `docs/studio/2026-12-21-owner-recording/notes.md`: first recording
- `docs/studio/2026-12-22-owner-recording-2/notes.md`: menus, garage and hub
- `docs/studio/2026-12-22-reference-research/README.md`: reference research
