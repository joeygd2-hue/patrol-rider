# Brief — Vehicle engineer

Driving quality is the project's single most important technical priority. Follow `docs/briefs/README.md`.

**Read:** ARCHITECTURE (all), GAME_DESIGN §3, `research/04-repository-audit.md` §9.2–9.3, `research/05`
§2, §3.1, §3.3, §10.4, §10.6, §10.9, §17 B–D.

**You own:** `src/shared/Vehicle/ChassisTypes.luau`, `ChassisSpec.luau`, `ChassisSim.luau`,
`Drivetrain.luau`, `Tires.luau` (+ helpers there, but NOT `VehicleBuilder`/`CivilianBuilder`/`Lightbar`),
`src/shared/Config/VehicleCatalog.luau`, `src/server/Services/VehicleService.luau`,
`src/client/Controllers/InputController.luau`, `VehicleController.luau`, `CameraController.luau`,
`RemoteVehicleController.luau`, `tests/sim/*`, `tests/specs/vehicle/*`, `tests/harness/ext/vehicle.luau`,
`docs/reports/vehicle-dynamics.md`.

## Build order

1. **Original raycast, single-rigid-body chassis** (learn from A-Chassis/OpenChassis, copy nothing — they
   are MPL). `ChassisSim.step(spec, state, input, body, contacts, dt)` is pure: no Instances, no services.
   Inputs: tune `spec`; a small flat mutable `state` (engine rpm, gear, shift timer, per-wheel angular
   velocity, steer angle, assist state); driver `input` (throttle, brake, steer, handbrake, shift
   requests, boost, transmission mode); body kinematics (CFrame, linear/angular velocity, mass, gravity);
   per-wheel ground contacts (hit, distance, normal, grip multiplier). Output: net force and torque on the
   body (world space, about the centre of mass), per-wheel visuals (suspension length, steer angle, spin
   delta, slip, load), telemetry (speed, rpm, gear, slip, grounded). Include suspension by natural
   frequency and damping ratio with bump stops and anti-roll; combined-slip tyres with load sensitivity
   and a friction-circle clamp; torque curve; auto and manual gearbox with shift time and rev limiter;
   RWD/FWD/AWD with simple limited-slip behaviour; engine braking; speed-sensitive steering; brakes with
   bias, ABS, traction control and a gentle stability assist (each switchable); handbrake; drag and
   downforce; governed top speed; a short Focus boost; natural reverse.
2. **Frame-rate robustness is the hard part.** The engine integrates the body at 240 Hz while our forces
   refresh once per rendered frame (20–240 FPS) in `RunService.PreSimulation`; extra sim steps per frame do
   not help the rigid body (physics does not advance between them — only internal state can sub-step).
   Every stiff term must be stable under a held force: semi-implicit spring/damper, tyre forces clamped to
   what would stop the contact-patch slip within the hold period (`m·v/dt`), low-speed blending so the car
   sits dead still on a slope. Gravity is 196.2 studs/s²; 1 stud = 0.28 m; tune in frequencies, ratios
   and g-multiples.
3. **Offline rig** `tests/sim/RigidBody.luau` + `tests/sim/VehicleRig.luau` (plain Lune modules, loaded
   with `t.load("sim/VehicleRig")` at the top of the spec function; they take `env` to reach the game
   modules). A 240 Hz semi-implicit rigid-body integrator with a box inertia tensor, flat ground plus
   optional slope/bank/bump, holding the chassis output for a configurable frame period. For EVERY catalog
   vehicle assert: motionless at rest at ride height at 20/30/60/144/240 FPS (no drift, oscillation, NaN);
   0–60 and 0–100 mph; governed top speed within 3% of the catalog value; 60–0 braking distance; skidpad
   lateral g; stable lane change at 100 mph; handbrake rotates the car; 30 FPS within a stated tolerance
   of 60 FPS; holds on a 15° slope; auto gearbox does not hunt; manual holds gear and hits the limiter;
   tier ordering; garage-card numbers match measurements.
4. **Catalog:** 14 vehicles (GAME_DESIGN §3): `sentinel`, `dart`, `outrider`, `sentinel_pi`, `vantage`,
   `warden`, `fury`, `outrider_hp`, `stratos`, `kestrel`, `warden_srx`, `vantor`, `apex`,
   `fury_interceptor`; starters `sentinel`, `dart`. Genuinely different handling profiles. Keep the stub's
   `VehicleDef` field names; type `chassis` properly. Slot ids: `paint, finish, rims, tires, tint, livery,
   spoiler, pushbar, lightbar, pattern, lightcolor, aux, siren, horn, interior, dash, seats, wheel, plate,
   setup`. Body styles: `sedan, compact, suv, muscle, sport, gt, super`. Audio profiles: `i4_compact,
   v6_sedan, v8_sedan, v8_muscle, v6_turbo, v12_exotic`. Prices 0 → ~900k credits.
5. **Client `VehicleController`:** starts when the local character sits in the DriveSeat of a model whose
   `OwnerUserId` is the local player; creates force instruments locally (e.g. `VectorForce` + `Torque` on a
   centre-of-mass attachment, world-relative); per-wheel `workspace:Spherecast`/`Raycast` excluding the
   vehicle and characters; sim in `PreSimulation`, read-back in `PostSimulation`; wheel visuals by writing
   each wheel `Hub`'s `Mount` Weld `C0` (contract in `VehicleBuilder`); publishes `Types.DriveState`;
   `Impact` from velocity discontinuities; auto/manual from the `transmission` setting; Trove teardown;
   recover request. `RemoteVehicleController` animates other players' wheels from replicated velocity.
6. **`InputController`:** keyboard, gamepad and the touch API behind the exact interface and action ids of
   ARCHITECTURE §6.2, on `UserInputService`. Frame-rate-independent steering smoothing; ignore
   `gameProcessedEvent`; `PreferredInput` device detection; `getBindingText`. Defaults: WASD/arrows, Space
   handbrake, Q lights up, Z lights down, R siren, H horn, E respond, X decline, T radar lock, F/G gadgets,
   LeftShift boost, C camera, V look back. Disable default character controls while driving.
7. **`CameraController`:** chase camera on `Core/Spring` with rotation lag, speed-scaled FOV, look-back,
   impact shake (`cameraShake` setting), per-vehicle feel; hood and cockpit views; restore on exit.
8. **Server `VehicleService`** (replace the stub; keep API and remote handlers): wait for
   `WorldService.Ready`; deploy through `VehicleBuilder.build` + `GarageService.getLoadout`; seat the
   character; assign network ownership explicitly; emergency state (`SetEmergency`, `SetHorn`, tones from
   `GameConfig.SirenTones`); `RequestRecover` to the nearest lane; **motion validation** at ~10 Hz with a
   leaky bucket (over-speed, impossible acceleration, teleports, NaN/inf) → `Violation`, reclaim ownership,
   reset; cleanup on leave/death; `GameConfig.Debug.AutoDeploy` deploys the active vehicle at the HQ spawn
   once profile and character are ready. Validation logic unit-tested as a pure function.
9. `docs/reports/vehicle-dynamics.md`: measured table for all 14 vehicles, assumptions, in-engine tuning
   checklist (symptom → spec field).
