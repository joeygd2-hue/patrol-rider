# Asset pipeline: vehicle meshes, traffic props, lights

How art reaches the game. The cloud session builds every vehicle procedurally from Parts (no asset ids)
so the game always looks complete; the local session (Blender + Studio) can replace bodies with meshes
that the builders pick up automatically. Contract text: `docs/LOCAL_SESSION.md` → "Vehicle mesh
contract v1". Nothing here has been run in the engine.

## Part-built fallback (what players see today)

`src/shared/Vehicle/VehicleBuilder.luau` + `Vehicle/Parts/*` + `Vehicle/Styles/*`:

- Seven silhouettes from `Styles/BodyStyles.luau` (hood/deck length, beltline, glass rake, tumblehome,
  arch gap, lamp signature) applied to the catalog's `BodySpec`. Geometry is pure
  (`Parts/Geometry.luau`) and unit-tested.
- Core shell (11 panels): dark underbody filling the wheel wells, front/rear fascias, front/rear
  sections above real wheel openings, two door skins, windscreen and rear-glass wedges, side glass,
  roof. Interior: dash, steering wheel, seat back, `ClusterScreen`, `DashScreen` (face `Back`).
  Twelve named lamps built dark with `OnColor`/`OffColor`; plates and the unit number are SurfaceGui
  text; wheels are a Rubber tyre plus a wider Metal rim on the Hub/Mount rig.
- **Instance budget** (ARCHITECTURE §9): <= 120 instances per drivable car with joints counted (one
  weld per part halves the room). The core plus the fullest accessory loadout always fit; optional
  details (`VehicleBuilder.DETAIL_ORDER`: grille, hood, mirrors, passenger seat, trunk, style extras,
  bumpers, console, exhaust, pillars, door cards, ...) fill what is left. Raising
  `VehicleBuilder.INSTANCE_BUDGET` adds detail without code changes; specs read the same constant.
- Loadouts: `Config/Customization` items carry `visual` fields resolved by `Styles/Looks.luau`;
  `applyLoadout` rebuilds accessories (lightbar, aux lights, push bar, spoiler, door markings) and
  details, recolours by `Skin`/`Panel` attributes, and writes light/siren/setup attributes. Safe on a
  deployed car.

## Mesh vehicles (`assets/models/vehicles/<vehicleId>.rbxm`)

Rojo maps `assets/models` to `ReplicatedStorage.Assets`; `VehicleBuilder.build` looks for
`Assets.vehicles.<id>` at build time (`Parts/MeshBody.luau`).

**Validation** (any failure → part-built body + one warning per vehicle naming the problem):
the template is a `Model`; it contains BaseParts `Body` and `Wheel`; empties `WheelFL/FR/RL/RR` exist
(Attachments or tiny parts); front wheels toward -Z and left wheels toward -X; overall size of
`Body`+`Trim`+`Glass`+`Interior` within 3 % (or 0.15 studs) of the catalog `BodySpec` length, width
and height; at most 30 visual parts.

**Loading**: the template frame is recovered from the wheel empties (centroid = wheelbase/track
centre, ground one wheel radius below), so where the model sat when saved does not matter. Parts are
cloned, made non-colliding/massless/welded; lamps move into `Lamps` and get the lamp attributes;
plate quads get a SurfaceGui `Gui`; screens get `Face = "Back"`; `Body` is recoloured by the paint
item. The game keeps its own invisible `Chassis` collider, `DriveSeat` (at `SeatDriver`) and wheel
rig: hubs sit at the template's wheel empties (`Mount.C0`, which the vehicle controller reads), the
`Wheel` mesh is instanced four times with the left side turned 180 degrees. The lightbar mounts at
`LightbarMount`; the unit number goes on a transparent carrier behind it.

**Checklist for a delivered model**: names exactly as the contract; parts unanchored, `CanCollide`
off; one material on `Body`; quads axis-aligned (plates facing -Z/+Z, screens facing +Z toward the
driver); run `tools/check.sh` after committing the `.rbxm` (the build must still pass) and look for the
`[VehicleBuilder]` warning in Studio Output.

## Traffic props (`assets/models/props/civ_<bodyId>.rbxm`)

Body ids: `sedan compact hatchback suv pickup van coupe boxtruck bus semi` (`Config/CivilianVehicles`).
A valid prop has a BasePart `Body` (the paintable shell; renamed `Shell` in game), optional `Trim`,
`Glass`, baked wheels, lamps `Head`, `BrakeL`, `BrakeR`, `IndicatorL`, `IndicatorR` and an optional
`Plate` quad; footprint within 5 % of the body type's length and width; few enough parts that the
car stays within 16 instances (the game adds an invisible `Body` collider, and the plate text).
Invalid props fall back to the part-built car with a warning.

## Emergency lights

`Vehicle/Lightbar.luau` builds roof bars (`led` 4 segments, `classic` housing + 4, `pro` 5 with a
takedown, `visor` 2 inside the windscreen, `beacon` 1, or none) and aux pairs (grille, mirror, rear
deck, rear amber advisor, push bar). Modules are named `L1.. R1.. W1 B1 <Aux>L/R` and carry `Group`,
`Side`, `Pos`, `Index`, `Color`, `OnColor`, `OffColor`. `Config/LightPatterns` holds eight pattern
sets x three stages plus reduced-flashing variants; `EmergencyLightsController` animates every
`PlayerVehicle` and `EmergencyLights`-tagged AI unit at server time + per-vehicle phase. A mesh
lightbar can replace the part one by carrying the same attributes on its light meshes.

## Blender (stretch; scripts NOT EXECUTED here)

`assets/blender/build_vehicles.py` blocks out `sentinel`, `outrider`, `warden`, `vantor` to the
contract (named meshes, empties, bevels, export to `assets/export/<id>/<id>.fbx`, `.blend` beside the
script). It was written without Blender and has only been syntax-checked; run it in Blender
(`blender --background --python assets/blender/build_vehicles.py -- sentinel`), fix what Blender
rejects, then model on top of the block-out. Keep a `NOTES.md` per model (dimensions, triangle counts,
materials, licence of any base asset), as `docs/LOCAL_SESSION.md` §C asks.
