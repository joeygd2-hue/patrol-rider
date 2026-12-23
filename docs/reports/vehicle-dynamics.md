# Vehicle dynamics report

Status: **offline-tested only, not yet run in the engine.** Every number below comes from
`tools/check.sh build && lune run tools/vehicle/{report,highspeed,roadrun,stalls}.luau` (2026-12-22) or
from `tests/specs/vehicle/*`. They check the model's maths against a 240 Hz rigid body
(`tests/sim/RigidBody.luau`), **not** Roblox physics.

## Model in one page

- `Shared/Vehicle/ChassisSim.step(spec, state, input, body, contacts, dt)` is a pure function:
  numbers in, numbers out, no Instances, services or Roblox datatypes (asserted by
  `ChassisSim.spec`). `Vehicle/ChassisBridge` converts to and from Roblox types;
  `Client/Controllers/VehicleController` is the thin engine binding.
- **Held-force robustness.** The engine integrates at 240 Hz but our force is refreshed once per
  rendered frame (20–240 FPS) and held. The step therefore predicts the body through the hold
  period with its own integrator in sub-steps of at most 1/120 s, re-evaluating suspension,
  tyres and driveline each sub-step, and returns the time-average of force and torque. The real
  body ends the frame with the velocity the fine-stepped prediction had; the next frame starts
  again from the real body, so prediction errors never accumulate. Wheel spin is solved
  implicitly against the tyre carcass spring; brakes are true friction elements that hold a
  wheel at exactly zero; a hold brake plus grade gravity keep a parked car dead still.
- **Tyres:** relaxation-length brush model (carcass deflection), combined slip clamped to a
  friction ellipse, load sensitivity, sliding fall-off to `slideGrip`.
- **Units:** studs, studs/s, radians inside. Tunes in kg, N·m, rpm, m² (drag area), Hz and damping
  ratios, g-multiples. Forces scale with whatever mass the body has (asserted for 10 vs 400 RMU).
  Engine torque gives real-world longitudinal acceleration; tyre grip and brakes are multiples of
  the world's gravity (196.2 studs/s², 5.6 real g), so lateral grip is arcade-strong (≈2–2.7 real g).
- **Grade gravity:** along the road surface only real-world gravity (`gradeGravity`, 35.04
  studs/s²) is kept, so slopes climb and roll like real ones while loads, jumps and landings keep
  the world's gravity. (Replaces the inherited fixed "slope assist" fraction.)
- **Effective centre of gravity:** the body's real centre of mass is the chassis part centre
  (builder contract); weight distribution and CG height are tuning values applied by taking wheel
  torques about the effective point.

## Measured table (60 FPS unless stated)

| Vehicle | Tier | Drive | hp | 0–60 s | 0–100 s | Top mph (gov.) | 60–0 studs (m) | Skidpad g @80 | Lane chg slip ° | Swerve slip ° | Handbrake ° (1.5 s) | 0–60 @30/20 FPS |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Corva Dart | 1 | FWD | 302 | 6.00 | 14.03 | 140.4 (141) | 56.9 (15.9) | 2.25 | 1.5 | 3.7 | 122 | 6.00 / 6.00 |
| Halberd Sentinel | 1 | RWD | 250 | 7.35 | 19.50 | 131.2 (132) | 58.6 (16.4) | 2.07 | 1.6 | 4.0 | 113 | 7.37 / 7.35 |
| Halberd Sentinel PI | 1 | AWD | 365 | 5.73 | 13.28 | 147.4 (148) | 56.4 (15.8) | 2.25 | 1.4 | 3.5 | 116 | 5.73 / 5.75 |
| Halberd Outrider | 2 | AWD | 400 | 5.52 | 13.30 | 149.1 (150) | 55.7 (15.6) | 2.21 | 1.3 | 3.2 | 109 | 5.53 / 5.55 |
| Brannock Patrolman | 2 | RWD | 292 | 6.35 | 15.57 | 145.1 (146) | 55.3 (15.5) | 2.28 | 1.5 | 3.7 | 113 | 6.37 / 6.40 |
| Corva Bastion | 2 | RWD | 355 | 6.83 | 17.92 | 133.2 (134) | 57.4 (16.1) | 2.11 | 1.6 | 4.0 | 111 | 6.83 / 6.85 |
| Marlow Vantage | 2 | AWD | 252 | 5.22 | 13.78 | 153.8 (155) | 54.6 (15.3) | 2.33 | 1.3 | 3.3 | 114 | 5.23 / 5.25 |
| Halberd Outrider HP | 3 | AWD | 475 | 4.72 | 11.57 | 163.0 (164) | 53.4 (15.0) | 2.32 | 1.3 | 3.2 | 108 | 4.70 / 4.75 |
| Kitsu Rally RS | 3 | AWD | 310 | 4.90 | 12.05 | 157.7 (159) | 52.9 (14.8) | 2.44 | 1.6 | 4.0 | 119 | 4.90 / 4.90 |
| Halberd Bruiser | 3 | AWD | 450 | 5.50 | 14.10 | 139.1 (140) | 56.6 (15.9) | 2.16 | 1.6 | 4.0 | 115 | 5.53 / 5.55 |
| Halberd Mustero GT | 3 | RWD | 460 | 4.08 | 9.32 | 165.3 (166) | 52.4 (14.7) | 2.47 | 1.5 | 3.8 | 116 | 4.10 / 4.15 |
| Brannock Warden | 3 | RWD | 485 | 4.20 | 9.97 | 174.1 (175) | 52.1 (14.6) | 2.45 | 1.4 | 3.5 | 114 | 4.20 / 4.20 |
| Vireo Stratos | 4 | AWD | 503 | 3.42 | 7.85 | 181.0 (182) | 50.1 (14.0) | 2.55 | 1.2 | 3.0 | 109 | 3.43 / 3.45 |
| Hayato Ronin | 4 | AWD | 565 | 2.90 | 6.77 | 195.2 (196) | 49.1 (13.8) | 2.61 | 1.2 | 3.0 | 111 | 2.90 / 2.90 |
| Corva Manta | 4 | RWD | 495 | 2.92 | 6.85 | 192.9 (194) | 49.5 (13.9) | 2.58 | 1.2 | 3.0 | 102 | 2.93 / 2.95 |
| Marlow Tourer R | 4 | AWD | 591 | 3.32 | 7.77 | 188.8 (190) | 49.5 (13.9) | 2.56 | 1.2 | 3.0 | 109 | 3.33 / 3.35 |
| Brannock Fury | 4 | RWD | 717 | 3.62 | 7.50 | 197.9 (199) | 51.0 (14.3) | 2.50 | 1.5 | 4.0 | 120 | 3.63 / 3.65 |
| Vireo Regent | 4 | AWD | 617 | 3.12 | 7.00 | 189.0 (190) | 49.5 (13.8) | 2.58 | 1.2 | 3.0 | 109 | 3.13 / 3.15 |
| Halberd Mustero Interceptor | 5 | RWD | 760 | 3.22 | 6.58 | 201.0 (202) | 48.7 (13.6) | 2.66 | 1.3 | 3.5 | 119 | 3.23 / 3.25 |
| Brannock Warden SRX | 5 | RWD | 797 | 3.50 | 7.13 | 201.9 (203) | 48.9 (13.7) | 2.61 | 1.3 | 3.4 | 115 | 3.53 / 3.55 |
| Aldric Argent R | 5 | RWD | 577 | 3.32 | 6.95 | 196.6 (198) | 47.7 (13.4) | 2.71 | 1.2 | 3.0 | 107 | 3.33 / 3.35 |
| Reinhart Kestrel S | 5 | AWD | 640 | 2.52 | 5.75 | 203.6 (205) | 47.4 (13.3) | 2.66 | 1.1 | 2.8 | 94 | 2.53 / 2.50 |
| Marlow Apex | 5 | AWD | 602 | 3.00 | 6.58 | 203.4 (205) | 46.8 (13.1) | 2.73 | 1.1 | 2.7 | 99 | 3.00 / 3.00 |
| Aurelia Colossus | 6 | AWD | 641 | 3.10 | 7.27 | 190.7 (192) | 46.7 (13.1) | 2.71 | 1.1 | 2.9 | 107 | 3.10 / 3.10 |
| Aurelia Vantor | 6 | AWD | 631 | 2.72 | 5.85 | 202.6 (204) | 45.6 (12.8) | 2.83 | 1.1 | 2.7 | 100 | 2.73 / 2.75 |
| Merrow Papilio | 6 | RWD | 710 | 2.72 | 5.28 | 210.9 (212) | 44.9 (12.6) | 2.90 | 1.1 | 2.9 | 103 | 2.73 / 2.75 |
| Aurelia Tempest | 7 | AWD | 730 | 2.70 | 5.90 | 216.3 (218) | 44.3 (12.4) | 2.91 | 1.0 | 2.6 | 97 | 2.70 / 2.75 |
| Delacourt Monarch | 7 | AWD | 1479 | 2.40 | 4.27 | 259.5 (261) | 42.8 (12.0) | 3.00 | 0.9 | 2.4 | 92 | 2.40 / 2.40 |

Columns: skidpad = steady full-lock lateral acceleration at 80 mph in real-world g (35.04
studs/s²). Lane change = one sine of 0.4 steer over 1.6 s at 100 mph; swerve = full steer, 30 FPS (the
steering limits its own angle at speed since round 3, so the stick values are larger than in the
2026-12-21 table and the two tables' slip columns do not compare). Garage-card 0–60 values are these
measurements rounded to 0.1 s; `tools/vehicle/calibrate.luau` fits `drivetrain.launch` to them.

`ChassisSim.step` cost: 0.041 ms average per 60 FPS call (2 sub-steps) under Lune — the Roblox VM
figure must be measured in engine (budget 0.3 ms).

## High speed (round 3)

The owner's report was "the physics is dog shit … whenever I drive at a fast speed". Old and new
code were driven by the same test driver over the same scenes, with the same hull contact.

### Causes shown offline

1. **Slab edges read as slopes.** A sphere cast that touches the lip of a road slab returns the
   edge's normal, not the road's. The sim held that tilted plane for a whole frame, so a 0.05-stud
   lip pushed like a ramp. `Vehicle/ChassisProbe` now rejects edge normals.
2. **Yaw damping vanished with speed.** Tyre damping of the car's rotation falls with 1/speed and
   nothing replaced it: every steering input at 200 mph was followed by a swing the other way.
3. **A key asked for far too much steering at speed**: a 0.1 s tap at 200 mph sent the car sideways at
   44–92 studs/s.
4. **Downforce was 5.6 times too weak** relative to weight (real-world force against the game's
   gravity).
5. **Road ramps were overlapping slabs** with lips at every joint (fixed in `World/Build/Roads`).
6. **`MotionValidator` reset honest cars** after short replication stalls.
7. **All engines shifted up at 5,900 rpm**, so high-revving cars never reached their power peak.

### Before and after

Lane change on a flat road, 60 FPS, keyboard:

| Car | mph | Yaw overshoot | Settles after | Peak slip | Lane error, studs | 0.1 s tap, studs/s |
|---|---|---|---|---|---|---|
| sentinel | 200 | 89 % → 26 % | 2.00 → 0.72 s | 20.6° → 4.2° | 12.2 → 0.6 | 44.3 → 7.9 |
| sentinel | 260 | 109 % → 31 % | 4.52 → 0.72 s | 32.1° → 4.0° | 7.1 → 1.1 | 42.0 → 7.1 |
| warden | 200 | 93 % → 25 % | 2.02 → 0.60 s | 28.4° → 3.7° | 16.1 → 0.6 | 85.4 → 9.1 |
| warden | 260 | 105 % → 29 % | 4.23 → 0.58 s | 45.4° → 3.5° | 16.6 → 0.0 | 58.3 → 8.3 |
| fury_interceptor | 200 | 95 % → 28 % | 1.85 → 0.50 s | 32.8° → 3.6° | 29.0 → 0.6 | 92.0 → 10.1 |
| fury_interceptor | 260 | 109 % → 32 % | 4.23 → 0.48 s | 49.3° → 3.3° | 21.1 → 0.3 | 54.1 → 9.4 |
| apex | 200 | 97 % → 20 % | 1.28 → 0.48 s | 22.4° → 3.1° | 21.6 → 0.6 | 70.9 → 10.8 |
| apex | 260 | 113 % → 25 % | 2.62 → 0.47 s | 35.9° → 2.9° | 7.8 → 0.7 | 67.1 → 10.4 |

The new roster also changed these cars' data sheets, so a small part of the difference is the car.

**The map was rebuilt on 2026-12-23** (`docs/reports/world.md`): what follows about the Beltway was measured on the old
road. On the new one: contact stays smooth at 100 mph everywhere and at 200 mph in the bay tunnel and on the bridge; the
plain test driver, who never brakes for a bend, leaves its lane at 200 to 280 mph in the bends of the Inner Loop.

The game's own Beltway parts (peak load change: 1 = momentarily weightless or doubled weight; speed
lost over the stretch while the driver tries to hold it):

| Stretch, car | mph / FPS | Peak load change | Hull strikes | Speed lost | Max yaw rate |
|---|---|---|---|---|---|
| straight + river bridge, sentinel | 263 / 30 | 1.82 → 0.36 | 14 → 0 | 26.6 % → 0.6 % | 115.0 → 0.0 °/s |
| straight + river bridge, apex | 200 / 30 | 0.89 → 0.40 | 3 → 0 | 17.5 % → 1.2 % | 113.3 → 0.0 °/s |
| straight + river bridge, apex | 263 / 30 | 2.95 → 0.48 | 52 → 0 | 3.5 % → 0.8 % | 44.3 → 0.0 °/s |
| straight + river bridge, apex | 263 / 144 | 2.92 → 0.65 | 0 → 0 | 0.8 % → 0.8 % | 0.0 → 0.0 °/s |
| north-east curve, sentinel | 200 / 60 | 0.56 → 0.09 | 96 → 0 | 57.1 % → 1.3 % | 120.0 → 16.1 °/s |
| north-east curve, apex | 200 / 60 | 0.15 → 0.15 | 0 → 0 | 52.2 % → 1.3 % | 104.1 → 16.8 °/s |
| north-east curve, apex | 263 / 60 | 0.97 → 1.85 | 372 → 35 | 78.2 % → 2.3 % | 147.4 → 17.2 °/s |
| crest at 12,980, sentinel | 200 / 60 | 0.37 → 0.09 | 0 → 0 | 58.5 % → 0.9 % | 136.9 → 13.5 °/s |
| crest at 12,980, apex | 263 / 60 | 0.40 → 0.20 | 0 → 0 | 57.4 % → 0.8 % | 179.8 → 13.9 °/s |

Synthetic seams, apex: lips of 0.05 studs at 200 mph, 30 FPS: hull strikes 139 → 0, peak load change
3.11 → 0.18; at 263 mph, 144 FPS 3.80 → 0.27.

False validator resets, one replication stall per second at 150 mph and above: 0.2 s stalls reset the
car after 18.3 s, 0.3 s after 2.3 s; now none up to 0.5 s and 263 mph.

### Still open

- Beltway corners, widened on 2026-12-22 (radii 2,200 / 2,000 / 2,100 / 2,000 studs; the tables above are from
  before). Driven again at 60 FPS with `tools/vehicle/beltway.luau` (now `roadrun.luau`, on the new map): every car holds all lanes at 200 mph (at most
  10.7 studs off its line). At 263 mph `apex` holds the north-east curve (0 hull strikes, 18 studs off its line; before:
  35 strikes and off the road) but still runs wide in the south-east one, and `sentinel` and `warden` run wide in both.
  Nobody holds 280 mph. This is meant: the fastest cars must lift in the corners.
- A steep crest (8 % up, 8 % down) taken at 263 mph still lands hard: peak load change 4.04 at 60 FPS
  (old code 1.85), 6–9 hull strikes (old 27–71). The three Beltway stretches driven have no
  such crest; the rest of the map was not searched.

### Only Studio can tell

| Watch for | Then tune |
|---|---|
| Car still ticks over slab joints: engine edge normals or box edges hitting the hull | `Vehicle/ChassisProbe`; `CHASSIS_SURFACE` in `VehicleService` |
| Hull bounces off kerbs or walls | `CHASSIS_SURFACE` (elasticity 0, friction 0.15) |
| Freezes at speed: world streaming, not physics | streaming radius and pause mode in `default.project.json` |
| Steering too calm or too nervous at 150+ mph | `steering.speedSlip`, `steering.rate` in `ChassisSpec` |
| Odometer or resets wrong with real latency | `MotionValidator.config` |
| Frame cost of up to 8 sphere casts | `Vehicle/ChassisProbe` |

## Slides and road joints (round 4, 2026-12-22)

Offline rig, not Roblox physics.

**Slides.** Target from the owner's video notes: slides that hold, a traction control switch. Before, a
keyboard driver (handbrake flick, then full throttle, countersteer over 38 degrees) held a slide for
0.2 to 1.5 s; from 75 mph all six cars tried ended in a spin, with traction control on or off.
`ChassisDrift` now takes over the slide angle:

| Situation | Result (7 cars, 45 / 75 / 110 mph, 30 / 60 / 144 FPS) |
|---|---|
| Traction control off, on the throttle, no steering | settles between 15 and 35 degrees and stays there |
| Steering into it / against it | opens to about 43 degrees / closes, then swings to the other side |
| Lifting off, or traction control on after a handbrake pull | caught within 1.5 s, at least 70 % of the speed kept |
| Handbrake held | still turns the car right round |
| No slide | same lane change as with traction control on, 100 to 200 mph |

The aid fades out between 119 and 169 mph. Switch: setting `tractionControl`, key 4, lamp TCS in the
cluster. The chase camera looks 60 % along the direction of travel in a held slide.

**Road joints.** `tools/vehicle/roadscan.luau` measures the surface every 0.5 stud under both wheel
tracks of every highway and ramp lane (372,000 studs): no height step over 0.015 studs and no hole, with
only the road parts and with the whole world built (`all`); `selftest` finds 8 of 8 known lips. The
sharpest change of slope was 1.5 % at each 60-stud piece of the river bridge ramps.
`Highway.elevationStep` is now 20: the worst load change at 263 mph fell from 0.59 to 0.31 of the car's
weight, for 192 more parts.

## Performance parts and odometer

`ChassisSpec.applyTuning(spec, effects)` is pure and follows contract C2; `Vehicle/ChassisTuning` reads
the parts from the model's `Tune_*` attributes on client and server (no `Config/Tuning` = stock car).
Top speed rises with the cube root of power. `VehicleService` adds up the distance `MotionValidator`
accepted and reports it every 5 s and when the car leaves; it is stored in the existing profile field
`vehicles[id].odometer` (studs) and shown as the model attribute `OdometerMiles`.

## What the specs assert (all 28 vehicles)

`tests/specs/vehicle/Dynamics.spec.luau` (364 tests): motionless at ride height at
20/30/60/144/240 FPS (drift < 0.01 studs over 4 s, no oscillation, finite, no hull contact);
drop from 1.5 studs settles at 20 FPS without bottoming; 0–60 within 0.1 s of the garage card;
governed top speed within 3 %; upshifts in order with no downshift under full throttle, zero
shifts while cruising at 35/55/75/95/120 mph; manual stays in gear, peaks at the limiter, honours
shift requests; 60–0 in 30–75 studs in a straight line; skidpad > 1.7 g with sideslip < 10°; lane
change with sideslip < 8°, heading error < 3°; swerve without a spin (peak sideslip < 20°, settles
straight); handbrake turn > 60° in 1.5 s at 40 mph; **20 and 30 FPS vs 60 FPS: 0–60 and braking
within 2 % (30 FPS) / 3 % (20 FPS), skidpad within 3 % / 5 %**; holds on a 15° slope facing up and
down (< 0.01 studs in 8 s) and starts uphill; reverses on held brake and returns to first; bump
and 10° bank. Also `Catalog.spec` (shape, tiers, bands, prices, distinct profiles),
`ChassisSim.spec` (purity, statics, mass scaling, NaN input, steering rate vs FPS, ABS, TCS,
boost), `ChassisProbe.spec`, `HighSpeed.spec` (seams, ramps, lane changes, 100–260 mph),
`ChassisTuning.spec` (parts), `Odometer.spec`, `InputController.spec`, `VehicleController.spec`, `CameraController.spec`,
`VehicleService.spec` (including the pure `MotionValidator`).

## Assumptions

- Chassis part centre = centre of mass; the seated character's mass (≈5 % of a chassis) is
  included through `AssemblyMass` (read once per second) but its CoM shift is ignored.
- Wheel casts are `workspace:Spherecast` of tyre radius from `castUp` above the ride-height hub
  along body-down; shape casts ignore parts already overlapping the start sphere.
- Network ownership arrives from the server; forces written before it are ignored by the engine.
- `VehicleSeat` occupancy drives ownership; the art team should set `RootPriority = 127` on the
  chassis part (`VehicleBuilder`, not owned here) so cosmetic parts never become the root.

## In-engine tuning checklist (symptom → spec field)

| Symptom | Look at |
|---|---|
| Car bounces or never settles after a drop | `suspension.*.dampingBump/dampingRebound` (raise), `frequency` (lower) |
| Car sits too low / bottoms out over crests | `suspension.*.travelBump`, `bumpStop`, `bumpStopRate` |
| Body rolls too much / too little | `suspension.*.antiRoll` |
| Understeer (pushes wide) | front `tires.front.grip`↑, `antiRoll` front↓ / rear↑, `steering.speedSlip`↑ |
| Oversteer / spins on lift-off or power | rear `tires.rear.grip`↑ or `slideGrip`↑, `drivetrain.diffLock`↓, `assists.stabilityAngle`↓ |
| Steering twitchy at speed | `steering.speedSlip`↓, `steering.rate`↓; InputController `STEER_RATE` |
| Slow to accelerate | `engine.shape.torque`, `gearbox.auto.launch`, `gearbox.final` |
| Doesn't reach governed speed | `engine.shape.torque/powerRpm`, `aero.dragArea`↓ |
| Auto gearbox hunts | `gearbox.upshift`, `Drivetrain.SHIFT_DWELL` |
| Braking distance wrong | `brakes.force`, `tires.*.longGrip`, `brakes.frontBias` |
| Car creeps on a slope | `gradeGravity`, `ChassisSim` `HOLD_BRAKE` |
| Wheels float above / sink into the road | `geometry.castUp/castLength`, body `wheelRadius`, `rideHeight` |
| Handbrake too weak / too strong | `brakes.handbrake` |
| Camera too stiff / loose | `CameraController` heading spring (`1.3 + 0.15·tier` Hz), `setupFeel` |
| Impacts fire on bumps | `VehicleController.IMPACT_THRESHOLD` |
| False motion violations | `MotionValidator.config` margins, `leak`, `capacity` |

In-engine checks still required: feel at 30/60/144 FPS on device; ownership hand-off on seat;
held-force stability against real collisions (rams, kerbs, walls); Spherecast behaviour on road
seams and bridge joints; per-frame cost in the Roblox VM; replicated wheel animation; camera
occlusion in tunnels.
