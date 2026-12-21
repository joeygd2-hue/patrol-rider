# Vehicle dynamics report

Status: **offline-tested only, not yet run in the engine.** Every number below comes from
`tools/check.sh build && lune run tools/vehicle/report.luau` (2026-12-21) or from
`tests/specs/vehicle/*`. They check the model's maths against a 240 Hz rigid body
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
| Corva Dart | 1 | FWD | 192 | 7.00 | 18.55 | 137.6 (139) | 57.3 (16.0) | 2.07 | 4.7 | 8.5 | 127 | 7.00 / 7.00 |
| Halberd Sentinel | 1 | RWD | 268 | 6.63 | 17.45 | 142.5 (144) | 58.7 (16.4) | 1.91 | 4.9 | 7.8 | 114 | 6.63 / 6.65 |
| Halberd Outrider | 2 | AWD | 383 | 5.32 | 14.17 | 151.5 (153) | 56.6 (15.9) | 2.03 | 4.0 | 7.4 | 111 | 5.33 / 5.35 |
| Halberd Sentinel PI | 2 | RWD | 374 | 4.92 | 12.18 | 160.6 (162) | 55.3 (15.5) | 2.13 | 4.2 | 7.5 | 113 | 4.93 / 4.95 |
| Marlow Vantage | 2 | AWD | 291 | 5.22 | 13.50 | 156.3 (158) | 55.2 (15.4) | 2.17 | 3.9 | 7.2 | 113 | 5.23 / 5.25 |
| Halberd Outrider HP | 3 | AWD | 499 | 4.17 | 10.70 | 172.0 (174) | 54.0 (15.1) | 2.18 | 3.5 | 6.9 | 108 | 4.17 / 4.20 |
| Brannock Warden | 3 | RWD | 520 | 3.83 | 8.72 | 178.6 (180) | 52.5 (14.7) | 2.26 | 4.0 | 11.1 | 114 | 3.83 / 3.85 |
| Brannock Fury | 3 | RWD | 578 | 3.23 | 7.62 | 183.8 (185) | 52.5 (14.7) | 2.26 | 3.9 | 16.6 | 119 | 3.23 / 3.25 |
| Vireo Stratos | 4 | AWD | 528 | 3.25 | 7.70 | 192.2 (194) | 50.4 (14.1) | 2.42 | 3.2 | 6.9 | 108 | 3.27 / 3.25 |
| Brannock Warden SRX | 4 | RWD | 751 | 2.92 | 6.45 | 195.9 (197) | 50.2 (14.1) | 2.37 | 3.3 | 11.2 | 114 | 2.93 / 2.95 |
| Kestrel GT-R | 4 | RWD | 612 | 3.25 | 7.38 | 198.6 (200) | 50.5 (14.1) | 2.39 | 3.5 | 9.1 | 109 | 3.27 / 3.25 |
| Brannock Fury Interceptor | 5 | RWD | 905 | 2.60 | 5.37 | 209.0 (210) | 48.7 (13.6) | 2.48 | 3.3 | 19.4 | 111 | 2.63 / 2.60 |
| Aurelia Vantor | 5 | RWD | 763 | 2.50 | 5.62 | 216.6 (218) | 47.9 (13.4) | 2.52 | 3.2 | 8.2 | 100 | 2.50 / 2.50 |
| Vireo Apex | 5 | AWD | 825 | 2.02 | 4.72 | 212.9 (214) | 45.5 (12.7) | 2.68 | 2.7 | 6.1 | 96 | 2.03 / 2.05 |

Columns: skidpad = steady full-lock lateral acceleration at 80 mph in real-world g (35.04
studs/s²). Lane change = one sine of 0.25 steer over 1.6 s at 100 mph (> 1 lane); swerve = 0.5
steer, 30 FPS, a deliberately violent input (heading swings ≈30°). Garage-card 0–60 values are
these measurements rounded to 0.1 s.

`ChassisSim.step` cost: 0.030 ms average per 60 FPS call (2 sub-steps) under Lune — the Roblox VM
figure must be measured in engine (budget 0.3 ms).

## What the specs assert (all 14 vehicles)

`tests/specs/vehicle/Dynamics.spec.luau` (182 tests): motionless at ride height at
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
boost), `InputController.spec`, `VehicleController.spec`, `CameraController.spec`,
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
