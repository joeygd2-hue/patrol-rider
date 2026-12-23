# Scale check against the owner's No Hesi recording (2026-12-22, local session)

Job 1 of the highway-only plan. One stud = 0.28 m.

## How it was measured

- Reference: the owner's daytime No Hesi recording (56 s, 1280 x 588, chase camera, 187 to 214 km/h), frames every
  2 s at full size. The car in it is a current BMW M3: 1.90 m wide, 1.43 m high, 4.79 m long (the maker's figures).
- On a frame, a width on the ground is compared with the car's width on the same screen row as the rear tyres, so both
  are at the same distance. Heights are scaled by the distance of their foot from the horizon line.
- Reading pixels by eye is good to about 10 %. Where the recording does not show a thing clearly, the row says
  **real** and gives the real Tokyo expressway figure from memory of published numbers; those want a second source
  before anything is built to the last stud.
- Ours: read from the running game (`main@2166008` merged), not from the config files.

## The table

| Thing | Reference | Studs | Ours now | Verdict |
|---|---|---|---|---|
| Car | 1.90 x 1.43 x 4.79 m | 6.8 x 5.1 x 17.1 | Sentinel 7.1 wide (8.0 with mirrors), 19.5 long, 6.5 high with light bar and aerial | right: our cars are true size |
| Lane, bay road | 1.86 and 2.06 car widths in two frames = 3.55 to 3.9 m. Real: 3.5 m | 12.5 | 12 (Beltway) | right. Use 12.5 |
| Lane, inner loop | real: 3.25 m | 11.6 | no such road yet | use 11.6: this is where it feels tight |
| Lanes per side | 3 to 4 on the bay road in the recording. Real inner loop: 2 | | 4 | bay 3 to 4, inner loop 2 |
| Edge line to wall | about 1.0 m where a wall runs beside the lane | 3.6 | shoulder 8, median side 6 | too wide. 3.5 on the inner loop, 7 to 9 on the bay road's outer side only |
| Concrete wall | 0.87 m measured. Real: 0.9 to 1.0 m | 3.1 to 3.6 | 3.5 (kit Barrier 3.6) | right |
| Steel rail on the wall | real: wall plus rail about 1.2 to 1.3 m | 4.3 to 4.6 in all | kit ParapetRail adds 1.2 | right |
| W-beam guard rail | real: top at 0.7 to 0.8 m | 2.5 to 2.9 | 2.7 | right |
| Noise wall | real: 3 to 8 m, 5 m common, top leaning in | 11 to 29, 18 common | 10.6, 13.1 with the glass | too low. 18, and 25 beside housing |
| Lamp height | real: 10 to 12 m on the bay road, 8 to 10 m on the wall of the inner loop | 36 to 43, 29 to 36 | pole 30, median pole 33.5, raised road 22 | bay road a little low: 38. Wall lamps 30 |
| Lamp spacing | owner's night recording: about 28 m. Real: 30 to 40 m | 100 to 140 | 100 on the Beltway, 220 on raised roads | 100 to 125 everywhere; 220 leaves dark gaps |
| Overhead sign | bottom edge about 5.1 m over the road, panel about 5.9 x 2.7 m (taking the gantry leg as 0.8 m wide, so plus or minus 25 %). Real minimum clearance 5.0 m | bottom 18 to 19, panel 21 x 9.6 | bottom 19, panel 25 x 13; kit SignBoard 36 x 11 | height right. Panel a little tall: 21 to 25 wide, 10 high, two side by side on a wide road |
| Tunnel | not in the recordings by day. Real: clearance 4.7 m, ceiling 5 to 6.5 m, two lanes plus 0.75 m each side on the inner loop | ceiling 18 to 23; width 28 to 30 for two lanes | ceiling 22, 65 wide (4 lanes), tiles to 16 | ceiling at the roomy end. Inner loop 18 to 19 and 30 wide; bay road 22 |
| Road over road | real: 4.7 m minimum under a deck, deck about 2 to 2.5 m deep | 17 clear, deck 7 to 9 | 22 to the next road | right |
| Single pier | real: column 2 to 3 m, spans 30 to 40 m | column 7 to 11, span 107 to 143 | shaft 8 x 9, every 106 | right |
| Lane line | real: 0.15 to 0.2 m wide, 8 m dash and 12 m gap | 0.5 to 0.7; 29 and 43 | not measured | for the new road |
| Curves | real: inner loop built for 50 to 60 km/h, radii from about 90 to 200 m. Bay road built for 80 to 100 km/h, radii 700 m and up, straights of 1 to 3 km | inner 320 to 710; bay 2,500 and up, straights 3,600 to 10,700 | corners 2,000 to 2,200 | the inner loop is what we lack: real tight curves between walls |
| Big bridge | real, Rainbow Bridge: towers 126 m, main span 570 m, deck about 50 m over the water | towers 450, span 2,040, deck 180 up | bridges rise 24 | a different thing altogether: needs towers and cables |
| **Car on screen at speed** | **28 to 32 % of the picture width at 187 to 214 km/h. Eye about 1.6 m above the road (just over the roof)** | eye 5.7 up | **29 % parked, but about 10 % at 100 mph and 9 % at 150 mph by the camera's own keys; eye 11.3 to 11.8 up, lens 82 to 88 degrees** | **the biggest mismatch. See below** |

## The camera is most of "the scale feels off"

Parked, our chase camera frames the car almost exactly as No Hesi does (29 % against 28 to 32 %). Then it pulls back
and up as the car speeds up, to the far view of the owner's first night recording: at 150 mph the car is a third of
the width and the eye is twice as high. A small car seen from high up makes the road look wide and the walls low,
whatever their real size. In No Hesi the camera stays put: the car keeps its size, the eye stays near roof height, and
the walls stand above the horizon line.

`VehicleLooks.Camera` keys that would match (the lens still widens a little for the feeling of speed):

| mph | distance | height | pitch | fov | car share at 16:9 |
|---|---|---|---|---|---|
| 0 | 17.5 | 6.4 | 9 | 70 | 31 % |
| 55 | 18.0 | 6.3 | 8 | 72 | 28 % |
| 100 | 18.4 | 6.2 | 8 | 75 | 26 % |
| 150 | 18.8 | 6.1 | 7.5 | 78 | 24 % |
| 220 | 19.5 | 6.0 | 7 | 82 | 21 % |

`targets`, `pitchRange` (15 to 20 today) and `horizonRange` in the same table are pinned by
`tests/specs/vehicle/ChaseCamera.spec.luau`, so this is the cloud session's change, with its tests.

## In short

1. Cars, lanes on the bay road, walls, rails, piers, sign height: already true to scale.
2. Too generous: shoulders (8 and 6 studs against 3.6), tunnel width, noise walls too low, lamps a little low.
3. Missing: a tight inner loop (11.6-stud lanes, 2 lanes, 3.5-stud shoulders, curves of 320 to 710 studs radius,
   tunnels 18 high) and a real bridge.
4. The camera at speed is the single largest cause of the wrong feel.

## Added later the same day: Ghost Driver, measured by the second local session

Full notes: `docs/studio/2026-12-22-ghost-driver-live/README.md` (a 7.5 minute night drive, same ruler: a 1.90 m car).
Where it agrees with the table above and where it does not, in studs:

| Thing | No Hesi and real Tokyo figures (above) | Ghost Driver | What I build to |
|---|---|---|---|
| Lane | 12.5 bay, 11.6 inner loop | 12 to 13, three lanes a side | unchanged |
| Median barrier | 3.1 to 3.6 | 3 to 3.6, with green paddles 2 high on top | unchanged; the kit has the paddles (`GlareScreen`) |
| Line to wall | 3.6 | 2.5 to 4.5 on the median side, 5.5 to 11 on the outer side | 3.5 inside, 7 to 9 outside on the bay road |
| Noise wall | 11 to 29 real | 8.5 to 9 | 18: the real figure, theirs reads low |
| Lamp height | 36 to 43 | about 57 (50 to 64, medium sure) | 34 on the wall for the inner loop, 45 on the bay road |
| Lamp spacing | 100 to 140 | about 90 | 100 |
| Sign or beam clearance | 18 to 19 | about 20 | 18.5 |
| Tunnel wall, lights | ceiling 18 to 23 | upright wall 14, lights at 18, one light 12.5 long every 23, 49 wide for three lanes | wall tiles to 14, clear height 18.5, one 12.5 light in each 25 module |
| Car on screen | 28 to 32 % at every speed | 23 % parked, 10 % from 65 mph up (constant after that), a nearer view at 16 to 17 % | two chase views: near (No Hesi) and far (Ghost Driver) |

The two games disagree most on the camera. The owner plays both, so that is a setting with two presets, not one answer.
