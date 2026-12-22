# Round 3: real-car quality. Shared contracts

Owner's request (2026-12-22): cars one to one with the real ones (only logo and name changed), interiors that work
(shifter, rev counter, speedometer, odometer), loud and raspy real engine sound that changes with the tuning, very
fast cars with physics that feel right at speed, and a garage like his recording with a police twist.
Quality bar: `coordination/LOCAL_DIRECTIVE.md` section 1. Reference: `docs/studio/2026-12-22-owner-recording-2/notes.md`
and the frames in `research/media/owner-recording-2/` (never commit them).

Rules for everyone: `CLAUDE.md` and `docs/ARCHITECTURE.md`; `--!strict`; the server decides outcomes; specs with every
feature; `tools/check.sh` green; build before running specs (they run against the built place). No model, sound or
script taken from another game. Own files only, listed below; anything else needs a note in your report.

## C1. Roster: 28 cars, 7 tiers

Existing ids stay (saved profiles). Real dimensions at 1 stud = 0.28 m; our names, no real brands in game text.

| Tier | id | Shape of | id | Shape of |
|---|---|---|---|---|
| 1 Cadet | `sentinel` | Crown Victoria P71 | `dart` | Chevrolet Impala police |
| 1 | `sentinel_pi` | Ford Taurus police | | |
| 2 Patrol | `outrider` | Ford Explorer PIU | `patrolman` | Dodge Charger Pursuit V6 |
| 2 | `bastion` | Chevrolet Tahoe PPV | `vantage` | Audi A4 B9 |
| 3 Highway | `warden` | Dodge Charger 392 | `mustero` | Ford Mustang GT (S550) |
| 3 | `rally_rs` | Subaru WRX STI | `bruiser` | Ford F-150 Raptor |
| 3 | `outrider_hp` | Dodge Durango SRT | | |
| 4 Interceptor | `stratos` | BMW M4 G82 | `regent` | BMW M5 F90 |
| 4 | `avanti_rs` | Audi RS6 Avant | `fury` | Dodge Challenger Hellcat |
| 4 | `ronin` | Nissan GT-R R35 | `stingray` | Chevrolet Corvette C8 |
| 5 Elite | `warden_srx` | Charger Hellcat widebody | `kestrel` | Porsche 911 Turbo S (992) |
| 5 | `apex` | Audi R8 V10 | `fury_interceptor` | Mustang Shelby GT500 |
| 5 | `argent` | Mercedes-AMG GT | | |
| 6 Exotic | `vantor` | Lamborghini Huracán | `colossus` | Lamborghini Urus |
| 6 | `papilio` | McLaren 720S | | |
| 7 Legend | `tempest` | Lamborghini Aventador | `monarch` | Bugatti Chiron |

`rally_rs`, `papilio` and similar ids are internal; display names are invented (a fictional maker and model). Speed,
grip and braking rise with the tier, but every tier keeps at least one easy car and one wild one.

## C2. Tuning (owned by the garage stream)

`src/shared/Config/Tuning.luau`: categories `engine`, `turbo`, `exhaust`, `transmission`, `tires`, `brakes`, `weight`,
`suspension`; stages 0 (stock) to 4; per stage a price and effects: `power`, `torque` (multipliers), `mass` (kg),
`grip`, `brake`, `shiftTime` (multipliers), `boostLag`, `loudness` (dB), `rasp`, `crackle` (0..1).
`Tuning.resolve(stages) -> Effects` is pure. The vehicle model carries integer attributes `Tune_<category>`, written by
the server. Physics consumes `Effects` in `ChassisSpec.applyTuning(spec, effects)`; sound reads the attributes.

## C3. Mesh packs (cars without uploads)

`src/shared/CarMeshes/<id>/init.luau` returns
`{ version = 1, triangles, parts = { { name, verts, tris, flags, chunks = { "D1", ... } } }, empties = { [name] = { x, y, z, ax, ay, az } } }`;
each child ModuleScript `D1`… returns one base64 string (under 180,000 characters). A part's chunks are joined, then decoded:

- header: `f32 minX minY minZ maxX maxY maxZ`
- per vertex: `u16 x y z` (0..65535 across the bounds), `i16 nx ny nz` (÷ 32767); with flag 1 also `u8 r g b`
- per triangle: `u16 a b c`, counter-clockwise from outside
- flag 2: only the right half (x ≥ 0) is stored; the loader adds the mirror image (x and nx negated, winding reversed)

Space: studs, ground y = 0, origin at the centre of the wheelbase, forward −Z, right +X (as `Geometry`).
`empties` hold a position and an optional axis (unit vector, 0 when unused).

Parts: `Body`, `Body_door|roof|hood|trunk|fascia|front|rear|mirror|spoiler` (white, coloured by the game), `Trim`
(vertex colours, gloss black and dark plastics), `Metal` (vertex colours: exhausts, badges), `Glass`, `Interior` (vertex
colours), the twelve lamps, `PlateFront`, `PlateRear`, `ClusterScreen`, `DashScreen` (flat quads).
Wheels, each around its own origin, axle along X, outer face toward +X: `WheelRim`, `WheelTire`, `WheelDisc` (spins),
`WheelCaliper` (does not spin); optional `RearRim`, `RearTire` when the rear is wider.
Moving parts, around their own origin with a pivot empty of the same name: `SteeringWheel` (axis toward the driver),
`Shifter` (axis = left-right hinge), `PedalThrottle`, `PedalBrake`, `NeedleRpm`, `NeedleSpeed`.
Empties also: `SeatDriver`, `LightbarMount`, `WheelFL/FR/RL/RR`, `ExhaustL`, `ExhaustR`, `EyeDriver`.
