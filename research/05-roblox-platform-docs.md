# 05 — Roblox platform API ground truth (PATROLRIDER)

**Compiled:** 2026-12-21. **Purpose:** exact identifiers/signatures/limits for a team writing Luau + Rojo code *without* Studio.

## Sources and how to read this file

| Tag | Source | Snapshot |
|---|---|---|
| **[DOCS]** | `Roblox/creator-docs` (the source of create.roblox.com/docs), local shallow clone | commit `ee698cc6` dated 2026-12-19 |
| **[DUMP]** | `MaximumADHD/Roblox-Client-Tracker` branch `roblox`, `Full-API-Dump.json` | Studio/client **version 0.751.0.7511598** |
| **[MANIFEST]** | same repo, `rbxManifest.csv` (file list of the shipped Studio build `content/` folder) | same version |
| **[LUAU]** | luau.org (syntax page, news recaps dated 2025-12-19 and 2026-12-18) | fetched 2026-12-21 |
| **[WEB]** | other public pages (DevForum, rojo.space, Roblox help/policy pages) | fetched 2026-12-21, URL given inline |

Docs paths below are relative to `content/en-us/` in creator-docs; the public URL is `https://create.roblox.com/docs/<path without .md>` (API reference: `https://create.roblox.com/docs/reference/engine/classes/<Class>`). Raw file: `https://raw.githubusercontent.com/Roblox/creator-docs/main/content/en-us/<path>`.

Conventions:

- Every class / property / method / event / enum item written in backticks in sections 2–14 was checked against **[DUMP]** unless marked otherwise. Signatures are shown as `Method(param: Type = default): ReturnType`.
- `[RO]` = read-only to game scripts. `[Yields]` = method yields (wrap in `pcall` when it does network I/O). `[NS]` = *NotScriptable* (can only be set in Studio / in the place file, e.g. through a Rojo `$properties` block). `[DEPR]` = tagged Deprecated in the dump.
- **UNVERIFIED** = could not be confirmed from the sources above. Do not rely on it without a Studio test.
- **(2025–26)** marks things that were added or changed in 2025 or 2026 (i.e. most likely to be missing from older tutorials, older tooling, and older model knowledge).
- Offline lint artifact: `research/data/api-dump-min.json` (same dump, compacted: classes → properties/functions/events/callbacks with types, tags, security, defaults; `enums`; `enumsDeprecated`). Inherited members are **not** flattened: walk `superclass`.

## Contents

1. Luau language · 2. Physics for vehicles · 3. Network ownership / Server Authority / vehicle networking model · 4. Remotes, replication, characters · 5. Instance streaming · 6. Data (DataStore, OrderedDataStore, MemoryStore, Messaging) · 7. Monetization · 8. AnalyticsService · 9. Audio (Audio API, TTS, built-in sounds) · 10. Input and camera · 11. UI · 12. World building from code · 13. Chat, filtering, social, badges, teleports, localisation · 14. Performance · 15. Policy · 16. Tooling (Rojo, Open Cloud publish / headless Luau / asset upload) · 17. Gotchas (55 items) · Appendix A: 2025–26 renames and deprecations

## Ten findings that change the plan (details in the sections)

1. **Server Authority is fully released (2026-07-09), opt-in**, with an official Racing template; it needs `StreamingEnabled`, deferred signals, fixed simulation and the Input Action System (§3).
2. **Input Action System is fully released (2026-06-11)** and is the documented input path for driving games (§10).
3. **`AudioTextToSpeech` is fully released**: 300 chars/request, `1 + 6×CCU` requests/min per experience, 30 voices by id string; **no oscillator/tone class exists**, and `AudioStreamWriter` (procedural PCM) is Studio-only (§9).
4. **Only 11 built-in `rbxasset://sounds/` files exist** and Roblox-account store audio has UI sounds but **no engines or sirens** (§9.7).
5. **Open Cloud can now publish places, run one-shot Luau, run persistent Team Test servers (beta, 2026-12-17), read server logs, upload assets, and create assets from Luau** — a no-Studio verification loop is feasible (§16).
6. **A wave of renames/deprecations**: `…Async` method names, `PhysicsService` → `workspace:`, `Lighting.Technology` → `LightingStyle`, `HapticService` → `HapticEffect`, reserved servers via `TeleportOptions.ReservedServerId`, `RaycastParams.ExcludeInstances` (Appendix A).
7. **DataStore limits are now experience-level** (`300 + CCU×k` per minute, shared with Open Cloud; storage `500 MB + 1 MB × lifetime users`); the 6-second same-key cooldown is gone (§6).
8. **Game-pass free trials (2026-12-02)** make "owns pass" a non-permanent fact; receipts can also be handled with `BindReceiptHandler` (§7).
9. **New games are visible only to age-checked 16+ accounts until the owner completes verification + the Kids & Select evaluation** (§15.1).
10. **A Rojo-built place has raw engine defaults** (no template lighting, Adaptive physics, Immediate signals, `Sensor` orientation) and cannot express instance references in JSON (§16.1, §17-A).
---

## 1. Luau language

Sources: [DOCS] `luau/*.md` (variables, strings, control-structures, operators, type-checking, native-code-gen), `reference/engine/libraries/*.yaml`, `reference/engine/globals/*.yaml`, `learn/more/luau.md`; [LUAU] https://luau.org/syntax , https://luau.org/news/2026-12-18-luau-recap-language-2026 , https://luau.org/news/2026-12-18-luau-recap-runtime-2026 , https://luau.org/news/2025-12-19-luau-recap-runtime-2025 .

### 1.1 Type checking and the new type solver

- Mode comment must be the first line: `--!nocheck`, `--!nonstrict`, `--!strict`. Place-wide default: `Workspace.LuauTypeCheckMode` (`Enum.LuauTypeCheckMode`: `Default`, `NoCheck`, `Nonstrict`, `Strict`).
- **New type solver (2025–26):** general release **November 2025**; it became the default for `nocheck`/`nonstrict` scripts, strict-mode projects "could opt in at that point" ([DOCS] `learn/more/luau.md`). Per-place switch: `Workspace.UseNewLuauTypeSolver` (`Enum.RolloutState`: `Default`, `Disabled`, `Enabled`) — **[NS]**, so set it in the place file, not from a script. `luau-analyze` uses the new solver by default as of 2026 ([LUAU] 2026 language recap).
- Consequence for us: `--!strict` files are analysed by whichever solver the place/tool selects. Write code that is clean under the **new** solver and pin our CLI analyzer (luau-lsp / luau-analyze) version in CI. Set `UseNewLuauTypeSolver = "Enabled"` in `default.project.json` so Studio and CI agree.
- Types exist only at analysis time; they never change runtime behaviour. `--!strict` does not make a script slower or faster.
- Type syntax that is safe everywhere: `type T = {...}`, `export type`, generics `<T>`, unions `A | B`, intersections `A & B`, optional `T?`, casts `x :: T`, `typeof(expr)` in type position, singleton string/boolean types, variadics `...T`, function types `(a: number) -> string`.
- New-solver-only features (work in Studio with the new solver; older external tools may reject): **user-defined type functions** (`type function name(t) ... end`, using the `types` library; can call `pcall`/`xpcall` since 2026), built-in type functions `keyof<T>`, `index<T, K>`, `rawget<T, K>`, `setmetatable<T, M>`, `getmetatable<T>`; `read`/`write` property modifiers and read-only indexers `{read T}` / `{read [K]: V}` (2026). Avoid these in shared runtime modules unless CI's analyzer is confirmed to support them.

### 1.2 Syntax that is safe (old, universally supported)

```lua
--!strict
local n = 0
n += 1; n -= 1; n *= 2; n /= 2; n //= 1; n %= 3; n ^= 2   -- compound assignment (no ++)
local s = "a"; s ..= "b"
local q = 7 // 2                      -- floor division (== math.floor(7/2)); x // 0 is inf/NaN, not an error
local label = if n > 0 then "pos" elseif n < 0 then "neg" else "zero"   -- if-expression; `else` is mandatory
local msg = `speed {math.floor(n)} mph`   -- string interpolation: backticks + {expr}
for i, v in {10, 20, 30} do end       -- generalized iteration (no pairs/ipairs needed); honours __iter
for k, v in someDictionary do end
for _, part in workspace:GetChildren() do if not part:IsA("BasePart") then continue end end   -- `continue`
local t = table.freeze({ a = 1 })     -- shallow, errors on write; table.isfrozen(t)
local copy = table.clone(t)           -- shallow copy, NOT frozen, keeps metatable
```

- String interpolation pitfalls ([LUAU]): `{{` is a parse error (write `\{` for a literal brace); a backtick string used as a call argument must be parenthesised — `print(`x {y}`)` is fine, but ``f`x` `` (call without parentheses) is not; not allowed in type annotations.
- Generalized iteration over an **array with holes** stops/skips unpredictably just like `pairs`; iteration order for the array part is 1..n, dictionary part is unordered.
- `table` library ([DOCS] `libraries/table.yaml`): `clear clone concat create find freeze insert isfrozen maxn move pack remove sort unpack` (`foreach`, `foreachi`, `getn` are **[DEPR]**). `table.create(n, value?)` preallocates. `table.find(t, value, init?)` is linear.
- `math` additions: `math.clamp`, `math.round`, `math.sign`, `math.noise(x, y?, z?)`; **(2025)** `math.lerp(a, b, t)`, `math.map(x, inmin, inmax, outmin, outmax)`, `math.isnan`, `math.isinf`, `math.isfinite`; **(2026)** constants `math.nan`, `math.e`, `math.phi`, `math.sqrt2`, `math.tau`. `x == math.nan` is always false — use `math.isnan(x)` (or `x ~= x`).
- `string`: `byte char find format gmatch gsub len lower match pack packsize rep reverse split sub unpack upper`. `utf8.graphemes`, `utf8.nfcnormalize`/`nfdnormalize` exist.
- `bit32`: `band bor bxor bnot lshift rshift arshift lrotate rrotate extract replace btest countlz countrz byteswap`.

### 1.3 `task` library (replaces `wait/spawn/delay`)

| Function | Semantics |
|---|---|
| `task.spawn(fnOrThread, ...)` → `thread` | runs immediately (up to first yield), then caller continues |
| `task.defer(fnOrThread, ...)` → `thread` | runs at the end of the current resumption cycle (same frame) |
| `task.delay(seconds, fnOrThread, ...)` → `thread` | resumes on the first `Heartbeat` after `seconds`; no throttling |
| `task.wait(seconds = 0)` → `number` (actual elapsed) | resumes on the next `Heartbeat` after `seconds`; `task.wait()` ≈ one frame |
| `task.cancel(thread)` | cancels and closes a thread so neither the scheduler nor manual resume can run it |
| `task.desynchronize()` / `task.synchronize()` | switch to parallel / serial phase (only meaningful under an `Actor`) |

Global `wait`, `spawn`, `delay` are **[DEPR]** ([DOCS] `globals/RobloxGlobals.yaml`): they throttle and can resume late. Also deprecated: `getfenv`/`setfenv` (disable optimizations). `tick()` is legacy — use `os.clock()` for durations (monotonic, high-resolution), `os.time()` / `DateTime.now()` for wall-clock, `workspace:GetServerTimeNow()` for a clock synchronised between server and clients.

**(2026)** `coroutine.finally(co, callback)` exists: callback gets `"finished", ...results` / `"error", err` / `"cancelled"`. New, so wrap usage behind a helper if we use it at all.

### 1.4 `buffer` and `vector`

- `buffer` (fixed-size mutable byte block; valid `RemoteEvent` argument and DataStore-unfriendly — encode to string for stores): `buffer.create(size)`, `fromstring`, `tostring`, `len`, `copy(target, targetOffset, source, sourceOffset?, count?)`, `fill(b, offset, value, count?)`, `readi8/u8/i16/u16/i32/u32/f32/f64(b, offset)`, matching `write*(b, offset, value)`, `readstring(b, offset, count)`, `writestring(b, offset, value, count?)`, **(2025)** `readbits/writebits(b, bitOffset, bitCount[, value])` (0–32 bits), **(2026)** `readvectorf32x2/x3`, `writevectorf32x2/x3`. Offsets are **0-based**, little-endian. Out-of-bounds access errors.
- `vector` library **(2025)**: `vector.create(x, y, z?)`, `vector.zero`, `vector.one`, `magnitude`, `normalize`, `dot`, `cross`, `angle(a, b, axis?)`, `floor`, `ceil`, `abs`, `sign`, `clamp(v, min, max)`, `lerp(a, b, t)`, `max(...)`, `min(...)`. Components via `.x/.y/.z` (also `.X/.Y/.Z`). In Roblox, `Vector3` values are the native Luau `vector` type (`typeof(v) == "Vector3"`; that `type(v) == "vector"` is long-standing behaviour but UNVERIFIED in the current docs), so `vector.dot(part.Position, dir)` works. `vector.normalize` of a zero vector yields NaN components (same hazard as `Vector3.Unit`): guard magnitude first.

### 1.5 Native code generation

- `--!native` at the top of a script, or `@native` before a function. Supported on **the server and on Android clients only** ([DOCS] `luau/native-code-gen.md`); elsewhere the script silently runs as bytecode. Good for the server-side traffic/AI math; it is not a client FPS tool. `--!optimize 0|1|2`: 1 is the default in Studio testing, **2 is the default in live games** ([DOCS] `luau/comments.md`) — leave it alone. Other directives: `--!nolint`.
- Annotating parameter types (`v: Vector3`, `b: buffer`) helps native codegen specialise.

### 1.6 Syntax to AVOID for tool compatibility **(all 2026, very new)**

These are documented and live, but were introduced in 2026; StyLua, selene, darklua, older luau-lsp/luau-analyze builds and syntax highlighters may fail to parse them, and a single parse error blocks a whole file from linting. Avoid until every tool in our pipeline is confirmed to accept them:

| Feature | Example | Status |
|---|---|---|
| `const` bindings | `const MAX = 100`, `const function f() end` | Documented for Roblox in [DOCS] `luau/variables.md`; contextual keyword |
| Conditional bindings | `if local n = tonumber(s) then ... end`, `while local x = next() do` | [LUAU] 2026 recap; Roblox-Studio availability UNVERIFIED |
| `export` of values | `export function f() end`, `export const X = 1` (module returns a frozen table; enables cyclic requires) | [LUAU] 2026 recap; Roblox availability UNVERIFIED. (`export type` is old and fine.) |
| Classes | `class` declarations | Explicitly "still experimental" — do not use |
| `declare extern type` | definition files only | not relevant to game code |

Also avoid: `getfenv/setfenv`, `loadstring` (requires `ServerScriptService.LoadStringEnabled`, server only), the legacy `wait/spawn/delay`, `string` method calls on literals without parentheses, and relying on `#t` for tables with holes.

### 1.7 Misc rules that matter

- Limit of **200 active locals per function** and 255 registers / upvalue limits still apply (2026 compiler reduces how often you hit it). Keep giant config modules as tables, not hundreds of locals.
- `require` in Roblox takes a `ModuleScript` instance (`require(script.Parent.Foo)`); all current creator-docs samples use instance requires; require-by-string (`require("./Foo")`) exists in Luau and newer Studio builds, but its in-game status is UNVERIFIED here, so use instance paths with Rojo. A ModuleScript runs once per Luau VM side (once on server, once per client; once per `Actor`).
- `typeof(x)` returns Roblox type names (`"Instance"`, `"Vector3"`, `"CFrame"`, `"EnumItem"`, `"buffer"`…); `type(x)` only knows Lua primitives + `"userdata"`, `"vector"`, `"buffer"`.

---

## 2. Physics for vehicles

Sources: [DOCS] `physics/adaptive-timestepping.md`, `physics/units.md`, `physics/assemblies.md`, `physics/mechanical-constraints.md`, `physics/mover-constraints.md`, `physics/network-ownership.md`, `reference/engine/classes/{Workspace,WorldRoot,RunService,BasePart,HingeConstraint,CylindricalConstraint,SlidingBallConstraint,SpringConstraint,VehicleSeat,Seat,Humanoid,Attachment,PhysicsService}.yaml`, `reference/engine/datatypes/{RaycastParams,RaycastResult,PhysicalProperties}.yaml`; [DUMP].

### 2.1 Units and stepping

- **Units:** 1 stud = 0.28 m; 1 RMU (mass unit) = 21.952 kg; `Workspace.Gravity` default **196.2** studs/s² (that is ≈ 54.9 m/s² at 0.28 m/stud — Roblox's default world is deliberately "heavy"; all spring/torque tuning must be done against the gravity value we actually ship; the docs list **35 studs/s²** as the "realistic" 9.8 m/s² value). Velocity is studs/s: `mph = studs/s × 0.28 × 2.23694 ≈ studs/s × 0.6263`; `km/h = studs/s × 1.008`.
- **Solver rate:** physics runs at **240 Hz** internally (≈4 "worldsteps" per 60 Hz frame). `Workspace.PhysicsSteppingMethod` (`Enum.PhysicsSteppingMethod`: `Default`, `Fixed`, `Adaptive`) is **[NS]** — set it in the place file. `Default` currently means **`Adaptive`** ([DOCS] enum page), so `Fixed` must be chosen explicitly. `Adaptive` puts easy assemblies in 60/120 Hz islands (up to 2.5× faster); the docs explicitly say **racing games should use `Fixed` (240 Hz)** for accuracy/stability, and that an island touching a 240 Hz island is promoted to 240 Hz anyway.
- **(2025–26)** `Workspace.UseFixedSimulation` (`Enum.RolloutState`, [NS]): enables `RunService:BindToSimulation()` (fixed-frequency callbacks, base 60 Hz), runs character controllers/joint transforms at fixed frequency and makes `time()` return fixed-step frame time. Required by Server Authority (§3).
- **(Dec 2026)** `Workspace.NextGenerationPhysicsSolver` (`Enum.RolloutState`, scriptable): "experimental next generation physics solver" — Studio Beta announced 2026-12-02 (DevForum topic 5012672). Leave `Default`; do not tune vehicle constants against it yet.
- `workspace:GetRealPhysicsFPS(): number` (per-peer physics rate; classic client speed-hack check: flag if > ~65–70), `workspace:GetPhysicsThrottling(): number`, `workspace:GetNumAwakeParts(): number`.

### 2.2 `RunService` frame events

Order within one frame on a client: **`PreRender` → `PreAnimation` → `PreSimulation` → [physics steps] → `PostSimulation` → `Heartbeat`** (then replication send). The server has no `PreRender`.

| Event (use this) | Args | Legacy name | Notes |
|---|---|---|---|
| `RunService.PreRender` | `deltaTimeRender: number` | `RenderStepped(deltaTime)` | Client only. Blocks rendering until handlers return — camera/visual-only work. |
| `RunService.PreAnimation` | `deltaTimeSim: number` | — | Before animations step. |
| `RunService.PreSimulation` | `deltaTimeSim: number` | `Stepped(time, deltaTime)` | Set forces/motor targets here. `deltaTimeSim` = time physics will step this frame (not accounting for throttling). |
| `RunService.PostSimulation` | `deltaTimeSim: number` | — | Read back results of the step. |
| `RunService.Heartbeat` | `deltaTime: number` | — | After physics; where `task.wait/delay` resume. Wall time since previous frame. |

- `RenderStepped` and `Stepped` are documented as *superseded* (not tagged Deprecated in the dump) — new code uses the `Pre*/Post*` names.
- **Variable frame rate:** default client cap is 60 FPS but "users can raise their frame rate cap up to 240 FPS on Windows" ([DOCS] `performance-optimization/identify.md`); mobile frequently runs 30 or lower. Any per-frame handler must scale by its delta argument; never assume 1/60. A controller that integrates its own state per frame (e.g. steering smoothing `x += k`) will behave differently at 30 vs 240 FPS — use `1 - math.exp(-rate * dt)` style smoothing or `BindToSimulation`.
- `RunService:BindToRenderStep(name: string, priority: number, fn: (dt: number) -> ())` / `:UnbindFromRenderStep(name)` — client only. `Enum.RenderPriority`: `First` = 0, `Input` = 100, `Camera` = 200, `Character` = 300, `Last` = 2000 (values per enum docs; pass `Enum.RenderPriority.Camera.Value + 1` to run right after the default camera).
- `RunService:IsStudio()`, `:IsServer()`, `:IsClient()`, `:IsRunning()`, `:IsRunMode()`, `:IsEdit()`.
- **(2025–26) fixed-step API** (needs `UseFixedSimulation`): `RunService:BindToSimulation(fn: (deltaTime: number) -> (), frequency: Enum.StepFrequency = Hz60, priority: number = 2000): RBXScriptConnection`; `Enum.StepFrequency` = `Hz60, Hz30, Hz15, Hz10, Hz5, Hz1`. Inside the callback **only members with "Simulation Access" may be touched** (others throw) — see `sim: true` in `api-dump-min.json`. Also `BindToAnimation(...)`, parallel variants `BindToSimulationParallel/BindToAnimationParallel`, `IsResimulating()`, `GetPredictionStatus(inst)`, `SetPredictionMode(inst, mode)`, events `Rollback(time)`, `Misprediction(time, instances, stats)`.

### 2.3 Spatial queries (`workspace:` = `WorldRoot`)

```lua
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude        -- Exclude | Include (legacy pair, still works)
params.FilterDescendantsInstances = { carModel }
params.CollisionGroup = "Default"                         -- respects that group's collision matrix
params.IgnoreWater = true
params.RespectCanCollide = true                           -- use CanCollide instead of CanQuery

local result = workspace:Raycast(origin, direction, params)    -- direction's LENGTH is the range; max 15,000 studs
if result then
	local part: BasePart = result.Instance     -- BasePart or Terrain
	local pos: Vector3 = result.Position
	local normal: Vector3 = result.Normal
	local dist: number = result.Distance
	local mat: Enum.Material = result.Material -- terrain material for Terrain hits
end
```

- Signatures: `Raycast(origin: Vector3, direction: Vector3, raycastParams: RaycastParams?): RaycastResult?`; `Spherecast(position: Vector3, radius: number, direction: Vector3, params: RaycastParams?): RaycastResult?`; `Blockcast(cframe: CFrame, size: Vector3, direction: Vector3, params: RaycastParams?): RaycastResult?`; `Shapecast(part: BasePart, direction: Vector3, params: RaycastParams?, cframeOverride: CFrame?, sizeOverride: Vector3?): RaycastResult?` (last two args are new).
- Returns **`nil` on miss** (always nil-check). Shape casts **do not report parts already overlapping the shape at the start** and throw on invalid radius/direction/too-large shape; for shape casts `Distance` is how far the shape travels, `Position` the contact point.
- `RaycastParams` fields ([DOCS]): `FilterDescendantsInstances`, `FilterType`, `IgnoreWater`, `CollisionGroup`, `RespectCanCollide`, `BruteForceAllSlow`, **(2026)** `ExcludeInstances: {Instance}?` and `IncludeInstances: {Instance}?` (can be combined; exclusion wins; documented as superseding the `Filter*` pair), `Margin: number` (inflates the shape; non-zero on `Raycast` turns it into a sphere cast), `SizeGradient: number`. Method `:AddToFilter(instances)`. The new fields are very recent — the `Filter*` pair is the compatibility-safe choice.
- A `RaycastParams` object is reusable — create once per wheel/vehicle, not per frame.
- Overlap: `GetPartBoundsInBox(cframe, size, overlapParams?)`, `GetPartBoundsInRadius(position, radius, overlapParams?)`, `GetPartsInPart(part, overlapParams?)` → `{BasePart}`; `OverlapParams.new()` has `FilterDescendantsInstances`, `FilterType`, `MaxParts`, `CollisionGroup`, `RespectCanCollide`, `Tolerance`, `BruteForceAllSlow`, plus (2026) `ExcludeInstances`/`IncludeInstances`; method `:AddToFilter()`.
- Deprecated: `FindPartOnRay*`, `FindPartsInRegion3*`, `IsRegion3Empty*`, `Ray.new`-based casting.
- A part is hit by queries when `CanQuery` is true (if `CanCollide` is true the part is always queryable; `CanQuery` only matters when `CanCollide` is false).

### 2.4 Constraints — exact properties

All constraints below inherit from `Constraint`: `Attachment0: Attachment`, `Attachment1: Attachment`, `Enabled: boolean`, `Visible: boolean`, `Color: BrickColor`, `Active: boolean [RO]`. A constraint is inert until both attachments are set (movers need only `Attachment0`), attachments must be parented to `BasePart`s (or Bones), and the parts must be in the DataModel under `Workspace`.

**Attachment frame:** `Attachment.Axis` = its local **X** axis ("primary axis", default `(1,0,0)`), `Attachment.SecondaryAxis` = local **Y** (default `(0,1,0)`); setting `Axis` re-orthogonalises `SecondaryAxis`. World-space twins: `WorldAxis`, `WorldSecondaryAxis`, `WorldCFrame`, `WorldPosition`. Easiest robust way to orient: `attachment.CFrame = CFrame.fromMatrix(pos, xAxis, yAxis)` (X = hinge/slide axis).

**`HingeConstraint`** — holds the two attachments at the same position with **X axes aligned**; rotation is about X; `CurrentAngle` is measured between the attachments' Y axes.

| Property | Type / default | Notes |
|---|---|---|
| `ActuatorType` | `Enum.ActuatorType` = `None` | `None`, `Motor`, `Servo` |
| `AngularVelocity` | number = 0 | Motor target, **rad/s** |
| `MotorMaxTorque` | number = **0** | Motor does nothing until this is > 0 |
| `MotorMaxAcceleration` | number = 500000 | rad/s² |
| `TargetAngle` | number = 0 | Servo target, **degrees** |
| `AngularSpeed` | number = 0 | Servo speed, **rad/s** (0 ⇒ servo does not move) |
| `ServoMaxTorque` | number = **0** | must be set |
| `AngularResponsiveness` | number = 45 | Servo sharpness |
| `LimitsEnabled` | boolean = false | |
| `LowerAngle` / `UpperAngle` | number = −45 / 45 | degrees |
| `Restitution` | number = 0 | 0–1, bounce at limits |
| `CurrentAngle` | number [RO] | degrees |
| `Radius` | number = 0.15 | visual only |

`SoftlockServoUponReachingTarget` is [DEPR]. Mixed units are the classic bug: **targets/limits in degrees, speeds in radians/second.**

**`SlidingBallConstraint`** (abstract base of `PrismaticConstraint` and `CylindricalConstraint`) — slide along `Attachment0`'s **X** axis: `ActuatorType`, `Velocity` (Motor, studs/s), `MotorMaxForce`, `MotorMaxAcceleration`, `TargetPosition` (Servo, studs), `Speed` (Servo, studs/s), `ServoMaxForce`, `LinearResponsiveness`, `LimitsEnabled`, `LowerLimit`, `UpperLimit` (studs along X), `Restitution`, `CurrentPosition [RO]`, `Size` (visual).

**`PrismaticConstraint`** — adds nothing; slides along X, no rotation allowed.

**`CylindricalConstraint`** — the linear members above **plus** an angular set: `AngularActuatorType` (`Enum.ActuatorType` = `None`), `AngularVelocity` (rad/s), `MotorMaxTorque` (= 0), `MotorMaxAngularAcceleration` (= 500000), `TargetAngle` (deg), `AngularSpeed` (rad/s), `ServoMaxTorque` (= 0), `AngularResponsiveness` (= 45), `AngularLimitsEnabled`, `LowerAngle`/`UpperAngle` (−45/45), `AngularRestitution`, `CurrentAngle [RO]`, **`InclinationAngle`** (= 0; "direction of the rotation axis as an angle from the X axis in the XY plane of Attachment0", range −180..180), `WorldRotationAxis: Vector3 [RO]`, `RotationAxisVisible`. For a suspension strut: point the attachments' X axis along suspension travel (up), set `InclinationAngle = 90` so the wheel spins about the attachment's Y axis (the axle), drive with `AngularActuatorType = Motor`, and add a `SpringConstraint` between the same two parts.

**`SpringConstraint`** — `Stiffness` (= **0**), `Damping` (= 0), `FreeLength` (= 1), `MaxForce` (= inf), `LimitsEnabled` (= false), `MinLength` (= 0), `MaxLength` (= 5), `CurrentLength [RO]`; visual: `Coils`, `Radius`, `Thickness`. Force = `Stiffness × (CurrentLength − FreeLength)` minus `Damping × relative velocity`, applied along the line between the attachments (it does not constrain direction — pair with a Prismatic/Cylindrical).

**Movers** (one attachment unless noted):

| Class | Properties (default) |
|---|---|
| `VectorForce` | `Force: Vector3` (1000,0,0), `RelativeTo: Enum.ActuatorRelativeTo` (`Attachment0`; also `Attachment1`, `World`), `ApplyAtCenterOfMass: boolean` (false) |
| `Torque` | `Torque: Vector3`, `RelativeTo` (`Attachment0`) |
| `LinearVelocity` | `VelocityConstraintMode: Enum.VelocityConstraintMode` (`Vector`; `Line`, `Plane`), `VectorVelocity: Vector3`, `LineDirection`/`LineVelocity`, `PrimaryTangentAxis`/`SecondaryTangentAxis`/`PlaneVelocity: Vector2`, `RelativeTo` (`World`), `ForceLimitsEnabled` (true), `ForceLimitMode: Enum.ForceLimitMode` (`Magnitude`; `PerAxis`), `MaxForce` (1000), `MaxAxesForce: Vector3`, `MaxPlanarAxesForce: Vector2`, `ReactionForceEnabled` |
| `AngularVelocity` | `AngularVelocity: Vector3` (rad/s), `MaxTorque` (= **0**), `RelativeTo` (`World`), `ReactionTorqueEnabled` (false) |
| `AlignPosition` | `Mode: Enum.PositionAlignmentMode` (`TwoAttachment`; `OneAttachment` uses `Position: Vector3`), `MaxForce` (10000), `MaxVelocity` (inf), `Responsiveness` (10), `RigidityEnabled` (false), `ApplyAtCenterOfMass`, `ForceLimitMode`, `MaxAxesForce`, `ForceRelativeTo`, `ReactionForceEnabled` |
| `AlignOrientation` | `Mode: Enum.OrientationAlignmentMode` (`TwoAttachment`; `OneAttachment` uses `CFrame`), `AlignType: Enum.AlignType` (`AllAxes`; `PrimaryAxisParallel`, `PrimaryAxisPerpendicular`, `PrimaryAxisLookAt`; `Parallel`/`Perpendicular` are deprecated items), `MaxTorque` (10000), `MaxAngularVelocity` (inf), `Responsiveness` (10), `RigidityEnabled`, `PrimaryAxisOnly`, `LookAtPosition`, `ReactionTorqueEnabled` |
| `LineForce` (2 att.) | `Magnitude`, `MaxForce`, `InverseSquareLaw`, `ApplyAtCenterOfMass`, `ReactionForceEnabled` |

Legacy `BodyVelocity`, `BodyGyro`, `BodyForce`, `BodyPosition`, `BodyAngularVelocity`, `BodyThrust`, `RocketPropulsion` are all **[DEPR]** (dump names the replacements: `LinearVelocity`, `AlignOrientation`, `VectorForce`, `AlignPosition`, `AngularVelocity`, `VectorForce`, `LineForce`).

Other joints: `WeldConstraint` (`Part0`, `Part1`, `Enabled`; keeps the *current* relative offset at the time both parts are set — position parts first, then assign), `RigidConstraint` (attachment-to-attachment weld), `Weld`/`Motor6D` (`JointInstance`: `Part0`, `Part1`, `C0`, `C1`, `Enabled`), `BallSocketConstraint`, `UniversalConstraint`, `RodConstraint`, `RopeConstraint`, `TorsionSpringConstraint` (`Stiffness`, `Damping`, `MaxTorque`), `PlaneConstraint`. `NoCollisionConstraint` (`Part0`, `Part1`, `Enabled`) disables collision between exactly two parts.

### 2.5 `BasePart` physics members

- Assembly state: `AssemblyLinearVelocity: Vector3`, `AssemblyAngularVelocity: Vector3` (rad/s) (both read/write, not replicated as properties), `AssemblyMass: number [RO]`, `AssemblyCenterOfMass: Vector3 [RO]` (world space), `AssemblyRootPart: BasePart [RO]`, `Mass [RO]`, `CenterOfMass [RO]` (local).
- Impulses: `ApplyImpulse(impulse: Vector3)` (at assembly COM), `ApplyImpulseAtPosition(impulse: Vector3, position: Vector3)` (**world-space** position), `ApplyAngularImpulse(impulse: Vector3)`. Impulse units = mass × studs/s (so `impulse = AssemblyMass * deltaV`). **Ownership rule:** on a server-owned part these only work from the server; on a client-owned part they work from that client (and from the server). A call from the wrong side silently does nothing.
- `GetVelocityAtPosition(position: Vector3): Vector3` — assembly velocity at a world point (use for per-wheel slip).
- `GetMass()`, `GetConnectedParts(recursive: boolean = false)`, `GetJoints()`, `GetTouchingParts()`, `CanCollideWith(part)`, `IsGrounded()`, `AngularAccelerationToTorque(angAccel, angVel?)`, `TorqueToAngularAcceleration(torque, angVel?)`.
- **(Oct 2026)** `BasePart:BindToCollisionSummaries(callback: ({summary}) -> ()): RBXScriptConnection` — once per frame after simulation, array of `{Time, Part0, Part1, Point, Normal, RelativeVelocity, Area}` per contact patch (`Normal` oriented relative to the subscribed part; `RelativeVelocity` = velocity of `Part1` relative to `Part0`). Not replicated — each peer only gets summaries for collisions it simulates (i.e. the network owner). No summaries for `CanCollide = false` parts or sleeping pairs; part must be under `Workspace`. This is the right primitive for impact speed/takedown detection, but it is new: wrap it and keep a `Touched` + velocity-delta fallback.
- `Touched(otherPart)` / `TouchEnded(otherPart)`: need `CanTouch = true` on both parts; fire only when at least one of the two is physically simulated (an anchored part never "touches" another anchored part; CFrame-moving an anchored part does not fire reliably); fired by the network owner, so client-owned parts report touches the server never saw.
- Collision flags: `CanCollide`, `CanTouch`, `CanQuery`, `CollisionGroup: string` (default `"Default"`, ≤100 chars), `Massless`, `RootPriority` (−127..127), `Anchored`, `EnableFluidForces`, **`AudioCanCollide`** (2026, acoustic simulation).
- `Massless = true` only takes effect when the part is welded to a part with mass and is **not** the assembly root. Root-part election ([DOCS] `physics/assemblies.md`): anchored > non-massless > higher `RootPriority` > size (with multipliers: `Seat`/`VehicleSeat` highest, then parts named `HumanoidRootPart`, then `Torso`). For a car, give the chassis collision part `RootPriority = 127` so the root never flips when cosmetic parts change.
- `CustomPhysicalProperties: PhysicalProperties` — constructors: `PhysicalProperties.new(material: Enum.Material)`; `PhysicalProperties.new(density, friction, elasticity)`; `PhysicalProperties.new(density, friction, elasticity, frictionWeight, elasticityWeight)`; **(2026)** 6-arg form adds `acousticAbsorption`. Clamps: density 0.0001–100, friction 0–2, elasticity 0–1, weights 0–100. Fields: `Density`, `Friction`, `Elasticity`, `FrictionWeight`, `ElasticityWeight`, `AcousticAbsorption`. Pair friction = weighted average `(fA·wA + fB·wB)/(wA + wB)` (same for elasticity) — to make a tyre's friction dominate the road's, give the tyre a large `FrictionWeight`. `CurrentPhysicalProperties [RO]` gives the effective values. To go back to material defaults, assign `PhysicalProperties.new(part.Material)` (whether assigning `nil` is accepted is UNVERIFIED in the current docs).

### 2.6 Collision groups

`PhysicsService` is **deprecated (2025–26)** "in favor of per-world collision group configuration through `WorldRoot`"; its calls forward to `Workspace`. Use:

```lua
workspace:RegisterCollisionGroup("Vehicles")              -- name must not be "Default"; max 32 groups incl. Default
workspace:RegisterCollisionGroup("Wheels")
workspace:CollisionGroupSetCollidable("Wheels", "Vehicles", false)   -- errors if either group is unregistered
part.CollisionGroup = "Wheels"
-- also: workspace:CollisionGroupsAreCollidable(a, b), :IsCollisionGroupRegistered(name),
--       :GetRegisteredCollisionGroups(), :GetMaxCollisionGroups(), :UnregisterCollisionGroup(name), :RenameCollisionGroup(from, to)
```

- Register groups in a server `Script` at startup before parts use them (the docs' script examples do exactly this; edit-time registration through Studio's Collision Groups editor is stored in the non-scriptable `Workspace.CollisionGroups` string, which a Rojo-built place will not have). Registering has a cost proportional to part count, so do it once. Deprecated: `PhysicsService:CreateCollisionGroup`, `:SetPartCollisionGroup`, `:GetCollisionGroupId`, `:CollisionGroupContainsPart`, `:RemoveCollisionGroup`, `:GetCollisionGroups`. (`PhysicsService:RegisterCollisionGroup` etc. still exist and forward — fine as a fallback if a tool rejects the `workspace:` form.)
- `Workspace.TouchesUseCollisionGroups` ([NS], default false): when true, non-colliding groups also suppress `Touched`.

### 2.7 Seats

- `VehicleSeat` (a `BasePart`): `Throttle: number` and `Steer: number` (integer −1/0/1, **not replicated**, docs mark them deprecated in favour of the float versions), **`ThrottleFloat: number`**, **`SteerFloat: number`** (−1..1, analog from thumbstick/touch), `Occupant: Humanoid? [RO]`, `Disabled: boolean`, `HeadsUpDisplay: boolean` (default **true** → shows the built-in speedometer; set false), `MaxSpeed` (25), `Torque` (10), `TurnSpeed` (1), `AreHingesDetected [RO]`. The `MaxSpeed/Torque/TurnSpeed` trio only drives legacy surface-hinge "Motor" joints rigidly attached to the seat — irrelevant for a constraint-based chassis; we read `ThrottleFloat`/`SteerFloat` (or our own input) and drive constraints ourselves.
- `Seat` (a `Part`): `Occupant [RO]`, `Disabled`. Both: `seat:Sit(humanoid: Humanoid)` (server; force-seat), sitting by touch creates a `Weld` named `SeatWeld` under the seat; destroying it or jumping unseats.
- `Humanoid.Sit: boolean` (true while seated; set `false` to stand), `Humanoid.SeatPart: BasePart? [RO]` (`Seat` or `VehicleSeat`), `Humanoid.Jump = true` exits the seat, event **`Humanoid.Seated(active: boolean, currentSeatPart: BasePart?)`** (`currentSeatPart` is `nil` when `active` is false). Detect occupancy on the seat with `seat:GetPropertyChangedSignal("Occupant")`.
- To stop players hopping out: `humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)` and re-enable on exit, or set `humanoid.JumpPower/JumpHeight = 0` while seated. To stop accidental seating, keep `seat.Disabled = true` and seat through `ProximityPrompt` + `seat:Sit(humanoid)`.
- A seated character's parts join the vehicle assembly → they add mass and shift the centre of mass. Set the character's parts `Massless = true` while seated (server) or accept ~character mass in tuning.
- `Seat` mechanics ([DOCS] `Seat.yaml`): touching an enabled seat creates a `Weld` named **`SeatWeld`** parented to the seat (character welded 2 studs above the seat); per-character per-seat re-sit cooldown is currently 3 s; `Player:RequestSeat()` exists in the dump but is `RobloxScriptSecurity` (not callable by game scripts).

---

## 3. Network ownership, Server Authority, and the vehicle networking model

Sources: [DOCS] `physics/network-ownership.md`, `scripting/security/network-ownership.md`, `scripting/security/{security-tactics,server-side-detection,client-server-boundary,device-trust}.md`, `projects/server-authority/{index,techniques}.md`, `workspace/streaming/index.md`, `reference/engine/classes/{RunService,Workspace,Player}.yaml`, enums `AuthorityMode`, `StepFrequency`, `PredictionMode`, `PredictionStatus`; [WEB] DevForum "[Full Release] Ship Fair And Competitive Games with Server Authority" (2026-07-09) https://devforum.roblox.com/t/full-release-ship-fair-and-competitive-games-with-server-authority/4727993 , "Server Authority: Improvements and What's Next" (2026-12-16) https://devforum.roblox.com/t/server-authority-improvements-and-whats-next/5035614 .

### 3.1 Classic distributed ownership (`Workspace.AuthorityMode = Automatic`, the default)

API (all on `BasePart`, **server-only** to call; they throw on the client and on anchored parts):

| Method | Notes |
|---|---|
| `part:SetNetworkOwner(player: Player? = nil)` | `nil` ⇒ server owns. Applies to the part's whole assembly, and for an un-anchored mechanism (assemblies joined by constraints) to **every assembly in the mechanism**. Disables auto ownership for it. |
| `part:GetNetworkOwner(): Player?` | `nil` = server |
| `part:SetNetworkOwnershipAuto()` | back to engine-chosen |
| `part:GetNetworkOwnershipAuto(): boolean` | |
| `part:CanSetNetworkOwnership(): (boolean, string?)` | check first; false + reason for anchored / welded-to-anchored parts |

Rules ([DOCS] `physics/network-ownership.md`):

- Server always owns anchored parts. Unanchored parts near a player's character are auto-assigned to that client. Anchoring a lone assembly loses its ownership setting; unanchoring returns it to automatic.
- **Seat pitfall (documented):** "if a player character sits in the `Seat` (passenger) and then another player jumps into the `VehicleSeat` (driver), the passenger gains physical ownership of the entire vehicle because they entered first." There is no reliable "VehicleSeat gives the driver ownership" guarantee — assign it explicitly:

```lua
-- Server Script
seat:GetPropertyChangedSignal("Occupant"):Connect(function()
	local humanoid = seat.Occupant
	local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
	if player then
		seat:SetNetworkOwner(player)          -- whole car mechanism
	else
		seat:SetNetworkOwner(nil)             -- or :SetNetworkOwnershipAuto(); nil keeps parked cars un-stealable
	end
end)
```

- "ensure you also assign ownership of any loose BaseParts on top of a vehicle to the same client."
- `SetNetworkOwner(nil)` for gameplay-critical objects is allowed but "may result in jittery physics interactions for clients" (a client-owned car hitting a server-owned car resolves the collision on two different peers with latency between them).
- Client-side physics (including owned parts) only simulates **inside streamed-in areas** when `StreamingEnabled` is on.

**What a client that owns a part can do** ([DOCS] `scripting/security/network-ownership.md`): teleport it anywhere, set any velocity including `Inf`/`NaN` (used to fling others), ignore collisions, change `WalkSpeed` etc. without any signal firing, and fire or suppress `Touched` for parts it owns. Roblox does not verify owner physics.

**What the server can and must validate in the classic model:**

1. Position deltas per tick vs a max speed for that vehicle (+ tolerance; leaky-bucket accumulator rather than one-shot checks; project onto XZ for ground vehicles; explicit exemptions for legitimate teleports/respawns).
2. `AssemblyLinearVelocity`/`AssemblyAngularVelocity` magnitude and finiteness (`x ~= x` NaN test, `math.abs(x) == math.huge`) — on violation, `SetNetworkOwner(nil)`, zero the velocities, re-seat or reset the car.
3. Never trust client-reported gameplay facts (pursuit caught, takedown, speed-trap reading, earnings). Recompute on the server from server-observed positions/velocities; treat `Touched` from client-owned parts as a hint only.
4. Every remote: type + range + NaN + rate limit + "is this player allowed right now" (§4).
5. Heuristic "suspicion score" rather than instant bans ([DOCS] `server-side-detection.md`). `workspace:GetRealPhysicsFPS()` on the client is a legacy speed-hack signal only.
6. **(Oct 2026) Device Trust API:** `Player.DeviceTrustLevel` (`Enum.PlayerDeviceTrustLevel`: `Pending`, `Unknown`, `None`, `Standard`, `Full`) — read on the server; always `Pending` in Studio; treat `Pending` as untrusted for ranked/leaderboard features. Useful for gating competitive leaderboards, not a physics check.

### 3.2 Server Authority (client prediction + rollback) — **status: Full Release, opt-in**

Timeline: Early Access 2025-10-07 → Client Beta 2026-04-30 → **Full Release 2026-07-09** ("now available for all creators", opt-in, not on by default) → performance/latency improvements 2026-12-16. Note: [DOCS] `scripting/security/network-ownership.md` still says "currently in beta" — that page is stale; the announcement and `projects/server-authority/` are authoritative. Official templates: Racing (place 134686834388911), Soccer, Laser Tag.

Enable (all in `Workspace`; set through the place file / Rojo):

| Property | Required value | Scriptable? |
|---|---|---|
| `AuthorityMode` | `Enum.AuthorityMode.Server` (other value: `Automatic`) | yes (dump), but set at edit time |
| `NextGenerationReplication` | `Enabled` | [NS] |
| `PlayerScriptsUseInputActionSystem` | `Enabled` | RobloxScriptSecurity |
| `SignalBehavior` | `Enum.SignalBehavior.Deferred` | [NS] |
| `UseFixedSimulation` | `Enabled` | [NS] |
| `StreamingEnabled` | `true` | yes |

("Setting AuthorityMode to Server automatically sets the following five" in Studio; a Rojo-built place must set all of them explicitly — UNVERIFIED whether the engine auto-fixes them at load.)

How it works:

- Server is the single source of truth and **owns everything**; "Server authority doesn't allow client network ownership". Clients send only inputs.
- Clients **predict**: by default the local character's `Humanoid`/`HumanoidRootPart`/`Animator` plus parts within a dynamic *simulation radius* around the character (radius scales with device capability). Prediction is per physics assembly: anything welded/constrained to a predicted part is predicted with it (so a car the character is seated in is predicted with the character). Force per instance with `RunService:SetPredictionMode(inst, Enum.PredictionMode.On | Off | Automatic)` (client only); query with `RunService:GetPredictionStatus(inst)` → `Enum.PredictionStatus.Authoritative | Predicted | None` ("if `Authoritative` or `Predicted`, scripts for that instance should run; if `None`, they need not").
- On mismatch the client **rolls back and resimulates** several frames inside one frame. Higher ping ⇒ more frames to resimulate ⇒ more client CPU; if the device cannot keep up the engine **injects input latency**. Physics cost is multiplied on clients — the Dec 2026 post states this directly.
- Gameplay code that affects the simulation must live in a **shared ModuleScript bound on both server and client** with `RunService:BindToSimulation(fn, frequency?, priority?)`. Inside it:
  - only members with **Simulation Access** may be read/written/called (others throw). From [DUMP] this includes: `BasePart` physics (`CFrame`, `AssemblyLinearVelocity`, `ApplyImpulse*`, …), all listed constraint properties (`HingeConstraint`, `CylindricalConstraint`, `SpringConstraint`, `VectorForce`, `Torque`, `LinearVelocity`, `AngularVelocity`, `Align*`), `Attachment` frames, `WorldRoot:Raycast/Spherecast/Blockcast/Shapecast/GetPart*`, collision-group methods, `Instance:GetAttribute/SetAttribute/FindFirstChild/GetChildren/Clone`, `VehicleSeat.ThrottleFloat/SteerFloat/Occupant`, `Seat.Occupant`, `Humanoid.Sit/SeatPart/Jump/…`, `InputAction:GetState()`, `Workspace.Gravity`, `TweenService` (3 members). Machine-readable list: `sim: true` in `api-dump-min.json` (527 members).
  - `Instance:Destroy()` and re-parenting existing instances are **not** allowed; record intent in an attribute and act in `PostSimulation` on the server.
  - use `time()` for simulation time (synchronised + rewinds on resim). `os.clock()`, `tick()`, `os.time()` are not synchronised.
  - custom state must be in **attributes** on predicted instances (mismatch triggers rollback). Limits: first **64 attributes** per instance replicate, name ≤ 50 chars, string values ≤ 50 chars.
  - `RunService:IsResimulating()` to suppress side effects; sounds/particles/UI are driven from `PreRender`/`RenderStepped` by *reading* sim state, and must tolerate mispredicted events.
- Inputs that affect the simulation must come through the **Input Action System** (`InputContext` under the `Player`, `InputAction:GetState()` read inside the bound function on both peers). `UserInputService.InputBegan` etc. must not feed the core sim.
- `RemoteEvent`s still work for discrete things but "aren't synchronized with the shared timeline" (ordering vs property changes not guaranteed; also true whenever `NextGenerationReplication` is on).
- Other documented limits/known issues: max 8 actively playing animation tracks per `Animator`; `VRService.AvatarGestures` unsupported; `Player:GetCameraState()` (server-readable `{CFrame, FieldOfView, ViewportSize}`) replaces the old camera `InputAction`; do not cache `AnimationTrack`s across frames.
- Debug: Server Authority Visualizer in Studio and (Dec 2026) in the client — `Ctrl+Shift+F6`; watch *Resim Steps* vs *Max Resim Steps* and *Input Latency*.

### 3.3 Recommendation for PATROLRIDER

**Write the vehicle controller once in the Server-Authority shape, ship v1 in the classic model, and keep the switch a place-file change.**

1. *Controller shape (both models):* a pure `step(vehicle, input, dt)` in a shared ModuleScript that (a) reads input from a small table/`InputAction` state, (b) reads/writes **only Simulation-Access members** (constraint motor/servo targets, `VectorForce.Force`, `ApplyImpulse`, raycasts, attributes), (c) keeps persistent state in attributes on the car, (d) never yields, never destroys, never touches UI/sound. Lint this against `sim: true` in the dump artifact.
2. *v1 = classic model* (`AuthorityMode = Automatic`): driver's client owns the car (`SetNetworkOwner(player)` on seat occupancy) and runs `step` in `PreSimulation`; server runs the validation list in §3.1 and owns parked/AI vehicles. Reasons: zero dependency on a mode the team cannot playtest blind; lowest client CPU on low-end mobile (no resimulation of 240 Hz vehicle physics); every tutorial/tool assumption holds.
   - Known weakness to design around: collisions between a client-owned police car and a server-owned AI suspect are resolved across the network (soft/late hits). Mitigate by giving the pursuing player ownership of the specific suspect vehicle during an active pursuit (`suspect:SetNetworkOwner(pursuer)`), with server-side sanity checks on its motion and server-decided outcomes.
3. *v2 = Server Authority* once Studio/device testing is possible: flip the six `Workspace` properties, bind the same `step` with `BindToSimulation` on server + client, feed it `InputAction`s. Gains: engine-level anti-cheat for speed/teleport, consistent car-vs-car physics for multiplayer pursuits. Costs to measure first: client CPU/injected input latency on phones, misprediction artefacts in dense traffic, and the 64-attribute / 50-char limits.
4. Regardless of model, use `PhysicsSteppingMethod = Fixed`, `StreamingEnabled = true`, deferred signals, and IAS input from day one — these are prerequisites for Server Authority and harmless in the classic model, so the later switch does not force a rewrite.

Do **not** rely on: `NextGenerationPhysicsSolver` (Studio Beta, Dec 2026), `Workspace.ImprovedPhysicsReplication` ([NS] rollout flag, undocumented behaviour), or automatic seat-based ownership.

---

## 4. Remotes, replication basics, character loading

Sources: [DOCS] `scripting/events/{remote,bindable,deferred}.md`, `scripting/attributes.md`, `studio/properties.md`, `scripting/security/client-server-boundary.md`, `reference/engine/classes/{RemoteEvent,UnreliableRemoteEvent,RemoteFunction,BindableEvent,BindableFunction,Instance,CollectionService,Players,Player}.yaml`; [DUMP].

### 4.1 API

| Class | Server side | Client side |
|---|---|---|
| `RemoteEvent` | `:FireClient(player: Player, ...)`, `:FireAllClients(...)`, event `OnServerEvent(player: Player, ...)` | `:FireServer(...)`, event `OnClientEvent(...)` |
| `UnreliableRemoteEvent` | same four members | same |
| `RemoteFunction` | `:InvokeClient(player, ...)` → `...` (yields), callback `OnServerInvoke = function(player, ...) return ... end` | `:InvokeServer(...)` → `...` (yields), callback `OnClientInvoke` |
| `BindableEvent` | `:Fire(...)`, event `.Event(...)` (same side only) | same |
| `BindableFunction` | `:Invoke(...)` (yields), callback `OnInvoke` | same |

There is no `FireClients(list)`; loop over players. `OnServerInvoke`/`OnClientInvoke`/`OnInvoke` are **callbacks** (assign with `=`), not events.

### 4.2 Guarantees and limits ([DOCS] `scripting/events/remote.md`, class pages)

- **`RemoteEvent`: reliable and ordered** per connection and direction, "including across different RemoteEvent instances". Ordering applies to when each handler *starts*; a yielding handler lets the next message start.
- **Rate limit:** `RemoteEvent` and `UnreliableRemoteEvent` "both have a limit of approximately **500 requests per second, per client**", client→server, "**shared among all remote events of the same type**". Reliable events over the limit are *delayed* (kept in order); unreliable events over the limit are *dropped*.
- **`UnreliableRemoteEvent`:** no delivery or ordering guarantee, no ordering relationship to other remotes; **payloads larger than 1,000 bytes are dropped** (both the guide and the class page say 1,000 — treat ~900 as our own budget to leave headroom for the engine's framing; in Studio a log line is printed, in production it is silent). Include a sequence number/timestamp and discard stale packets.
- **No handler connected:** messages queue (bounded by count and memory) and are delivered when a handler connects; when the queue is full they are discarded with a `Remote event invocation discarded` error. So connect handlers before anything can fire, on both sides.
- **`RemoteFunction` pitfalls:** `InvokeClient` — "If the client throws an error, the server throws the error too. If the client disconnects while it's being invoked, `InvokeClient()` throws an error. **If the client doesn't return a value, the server yields forever.**" ⇒ never call `InvokeClient` from the server (an exploiter can hang or error your thread). `InvokeServer` is acceptable for request/response (shop purchase, data fetch) but: always `pcall` on the client, never yield unboundedly in `OnServerInvoke`, and remember there is no built-in timeout. No ordering guarantee between RemoteFunction calls and RemoteEvent messages.
- **Argument rules:** tables are deep-copied (identity lost, metatables dropped); mixed tables lose data — a table must be either an array (1..n without holes) or a string-keyed dictionary; non-string keys are converted to strings; functions cannot be sent; instances that are not replicated to the receiver (e.g. things in `ServerStorage`, or not yet streamed in) arrive as `nil`. Roblox datatypes (`Vector3`, `CFrame`, `Color3`, `EnumItem`, …) and replicated `Instance` refs are fine; avoid `nil` holes in any table. Sending a `buffer` over remotes is widely used but is not stated on the current remotes page (UNVERIFIED in [DOCS]). Under streaming, an instance reference can arrive **before** the instance exists on the client (§5).
- **Replication order is not guaranteed between remotes and property/attribute changes:** "if a server script changes a property … and then calls `FireAllClients()`, the property change might replicate to the client before or after `OnClientEvent` fires" ([DOCS] `scripting/attributes.md#replication-order`). With `NextGenerationReplication` this is explicitly called out. Put everything a handler needs in the remote's payload, or key off `GetAttributeChangedSignal`.
- **Deferred signals:** `Workspace.SignalBehavior` (`Enum.SignalBehavior`: `Default`, `Immediate`, `Deferred`, `AncestryDeferred`; [NS]). `Default` currently equals `Immediate` but "will eventually switch" to `Deferred`; templates ship `Deferred`, Server Authority requires it. Under `Deferred`, handlers run at the next resumption point (not inside the firing call), so patterns like "fire a BindableEvent and read a flag the handler sets on the next line" break; a connection made after the fire in the same frame can still receive nothing/older state. Re-entrancy depth limit is 10. **Code as if `Deferred` is on.**

### 4.3 Security checklist for every client→server remote ([DOCS] `client-server-boundary.md`)

1. First parameter `player` is engine-supplied and trustworthy; everything after it is attacker-controlled (wrong types, extra args, `nil`, huge strings/tables, `NaN`, `inf`, instances the player should not reference).
2. Type-check with `typeof()`; for numbers also reject NaN/inf: `if typeof(n) ~= "number" or n ~= n or math.abs(n) == math.huge then return end`. NaN passes naive range checks (`NaN < 0` and `NaN > max` are both false).
3. Validate values and context: range, string length (`#s`/`utf8.len`), ownership ("does this player own this car?"), distance ("is the player near the garage?"), state ("is a pursuit active?"), cooldowns.
4. Rate-limit per player per remote on the server (token bucket); drop or kick on sustained abuse.
5. Server decides outcomes and amounts. The client never sends "give me N cash", prices, damage, or product results.
6. `ProximityPrompt.Triggered`, `ClickDetector.MouseClick`, `DragDetector` and `Touched` on client-owned parts are also client-triggerable — re-validate distance/state on the server.
7. Never expose DataStore keys/scopes or `ProcessReceipt`-style grants through generic "set value" remotes.

### 4.4 Attributes and tags

- `Instance:SetAttribute(name: string, value: any)` (`nil` removes), `:GetAttribute(name): any?`, `:GetAttributes(): {[string]: any}`, `:GetAttributeChangedSignal(name): RBXScriptSignal`, event `AttributeChanged(name: string)`.
- Name rules: alphanumerics plus `.`, `-`, `/`, `_`; no spaces; ≤ 100 characters; must not start with `RBX`. Unsupported value types throw.
- Supported value types ([DOCS] `studio/properties.md`): `string`, `boolean`, `number`, `UDim`, `UDim2`, `BrickColor`, `Color3`, `Vector2`, `Vector3`, `CFrame`, `NumberSequence`, `ColorSequence`, `NumberRange`, `Rect`, `Font`. **Not** supported: tables, instances (`Instance` refs), `EnumItem` — store an enum's `.Name`/`.Value`; use an `ObjectValue` for instance refs.
- Attributes replicate server→client like properties (never client→server). Under Server Authority only the first 64 attributes per instance, names ≤ 50 chars and strings ≤ 50 chars replicate (§3.2).
- Tags: `instance:AddTag(tag)`, `:RemoveTag(tag)`, `:HasTag(tag)`, `:GetTags()`; `CollectionService:GetTagged(tag): {Instance}`, `:GetInstanceAddedSignal(tag)`, `:GetInstanceRemovedSignal(tag)`, `:AddTag(inst, tag)`, `:HasTag(inst, tag)`, `:GetAllTags()`. Tags replicate server→client; "tags added client-side will be dropped if the server later adds or removes a tag on that instance". With streaming, `GetInstanceAddedSignal`/`RemovedSignal` fire on the client as tagged instances stream in/out — this is the recommended pattern for client-side per-object setup (always pair `GetTagged` loop + added signal).
- **(2026)** `Instance:QueryDescendants(selector: string): {Instance}` (CSS-like selector over class/name/tags/properties/attributes) and `CollectionService:CreateCollection(query, root?)` exist. New; optional.

### 4.5 Characters and spawning

- `Players.CharacterAutoLoads: boolean` (default true). When false, no character spawns (including on join) until the server calls **`player:LoadCharacterAsync()`** `[Yields]`. **(2025–26)** `Player:LoadCharacter()` is now **[DEPR] → `LoadCharacterAsync`** (same behaviour: destroys the old character, clears `Backpack` and `PlayerGui` contents with `ResetOnSpawn = true`). Also `LoadCharacterWithHumanoidDescriptionAsync(desc)`.
- `Players.RespawnTime: number` (default 5 s; only used when `CharacterAutoLoads` is true).
- `Player.RespawnLocation: SpawnLocation?` — must be under `Workspace` and either `Neutral = true` or its `TeamColor` equals the player's. Otherwise spawn is chosen among eligible `SpawnLocation`s. For garage/station spawns, set this on the server before `LoadCharacterAsync()`, or `character:PivotTo(cf)` on `CharacterAdded`.
- Events: `Players.PlayerAdded(player)`, `Players.PlayerRemoving(player, reason: Enum.PlayerExitReason)` (second arg is new), `player.CharacterAdded(character: Model)`, `player.CharacterRemoving(character)`, `player.CharacterAppearanceLoaded(character)`. Always handle players already present: `for _, p in Players:GetPlayers() do onPlayerAdded(p) end` after connecting (in Studio the player can exist before the script runs).
- `Workspace.RejectCharacterDeletions` / `Workspace.PlayerCharacterDestroyBehavior` are [NS] rollout flags; assume characters are `:Destroy()`ed on respawn/leave (connections die with them) and that clients cannot delete other characters.
- `Player:RequestStreamAroundAsync(position: Vector3, timeOut: number = 0)` `[Yields]` — server-side request to pre-stream the area before teleporting a character/vehicle; "temporary", "no guarantees of what will be streamed in"; wrap in `pcall` and do not call it in tight loops. Related: `Player.ReplicationFocus: Instance?` (server-set; default = character's `PrimaryPart`), `Player:AddReplicationFocus(part)`, `:RemoveReplicationFocus(part)` (each extra focus costs about as much server streaming work as an extra player).
- `Player:GetNetworkPing(): number` (seconds, round trip), `Player:Kick(message?)`, `Player:GetJoinData()`, `Player.UserId`, `.DisplayName`, `.Name`, `.AccountAge`, `.MembershipType`, `.HasVerifiedBadge`, `Player:IsVerified()`.

---

## 5. Instance streaming

Sources: [DOCS] `workspace/streaming/{index,techniques,slim,frustum}.md`, `reference/engine/classes/{Workspace,Model,Player}.yaml`; [DUMP].

### 5.1 Properties (set in the place file; the docs call them all non-scriptable)

| `Workspace` property | Type / values | Default / recommendation from docs |
|---|---|---|
| `StreamingEnabled` | boolean | set explicitly to `true`; **required** by Server Authority |
| `StreamingMinRadius` | int (studs) | **64** — "use the default … to maximize how much the engine can scale the game down for low-end devices" |
| `StreamingTargetRadius` | int (studs) | **1024**; max distance content streams in **and** the max distance players see full-detail parts; must be > min radius |
| `StreamingIntegrityMode` | `Enum.StreamingIntegrityMode`: `Default`, `Disabled`, `MinimumRadiusPause`, `PauseOutsideLoadedArea` | recommended `PauseOutsideLoadedArea` ("simulation of the replication focus is paused when any part of its bounding box is not in a streamed-in area"); `MinimumRadiusPause` pauses all client simulation until the min radius is loaded |
| `StreamOutBehavior` | `Enum.StreamOutBehavior`: `Default`, `LowMemory`, `Opportunistic` | `LowMemory` (default) only streams out under memory pressure; `Opportunistic` removes regions beyond target radius even without pressure |
| `ModelStreamingBehavior` | `Enum.ModelStreamingBehavior`: `Default`, `Legacy`, `Improved` | recommended **`Improved`** (models with parts stream in/out with their parts instead of all Model containers replicating at join) |
| `PredictiveStreamingMode` | `Enum.PredictiveStreamingMode`: `Default`, `Enabled`, `Disabled` | (2026) proactively streams likely-needed areas (respawn points, area just left via CFrame change) |
| `StreamingAdaptiveRadius` | boolean | present in [DUMP], not documented in [DOCS] — UNVERIFIED semantics, leave default |

Per player: `Player.FrustumStreaming` (`Enum.FrustumStreamingMode`: `Default`, `Enabled`, `Disabled`, `Automatic`) — (2026) camera-frustum-aware streaming, see `workspace/streaming/frustum.md`.

### 5.2 Behaviour that matters for vehicles and client scripts

- Streaming applies only to descendants of `Workspace`. `ReplicatedStorage`/`ReplicatedFirst` content always replicates fully (so vehicle *templates* kept there are fully present on clients; clones parented into `Workspace` are streamed).
- **Assemblies stream in as complete units** "including their associated Constraints and Attachments" (exception: anchored assemblies stream part-by-part). Assemblies stream out only when *all* their parts are eligible. A car mechanism made of several assemblies joined by constraints (chassis + wheels) is several assemblies — make the car **one `Model` with `ModelStreamingMode = Atomic`** so chassis, wheels, seats, constraints and child scripts arrive together.
- "Avoid creating moving assemblies with unnecessarily large numbers of instances, as all of the instances streaming in unison may cause network/CPU spikes" ⇒ keep per-vehicle instance count low (target: tens, not hundreds); move cosmetic detail into few MeshParts.
- **Client physics only simulates in streamed areas** — "including prediction and resimulations … even for locally created instances and for Persistent instances". A client-owned car that outruns streaming gets paused by `StreamingIntegrityMode`; high-speed driving needs `StreamingTargetRadius` comfortably above `speed × expected stall time` and `Player:RequestStreamAroundAsync()` before teleports.
- Stream-out parents the instance to `nil` (not destroyed): `ChildRemoved`/`DescendantRemoving` fire on ancestors; local-only property changes on it may be lost when it streams back in; client references become stale. Client code must tolerate any `Workspace` part/model disappearing and reappearing.
- Instances created by client scripts are exempt from stream-out unless parented under a server-created instance.
- `Model.ModelStreamingMode` (`Enum.ModelStreamingMode`: `Default`, `Atomic`, `Persistent`, `PersistentPerPlayer`, `Nonatomic`):
  - `Nonatomic` (default behaviour): parts arrive piecemeal → every child access needs `WaitForChild`/nil checks.
  - **`Atomic`**: all *initial* descendants arrive together when any descendant part is eligible; the whole model streams out together. Client scripts must still `WaitForChild` the model itself, but not its descendants. Instances **added later** to an already-replicated atomic model are *not* atomic.
  - `Persistent`: sent to every client shortly after join (before `Workspace.PersistentLoaded(player)` fires — client code waits on that event), never streams out. "Intended for very rare circumstances"; do not use to dodge streaming. Use for e.g. a tiny map-anchor/dispatch-marker model, not for the city.
  - `PersistentPerPlayer`: persistent only for players added with `model:AddPersistentPlayer(player)` (remove with `:RemovePersistentPlayer(player)`, list with `:GetPersistentPlayers()`); atomic for everyone else. Good fit for **the player's own patrol car**.
  - Nesting a persistent model inside an atomic one makes the atomic one effectively persistent — keep hierarchies flat.
- `Model.LevelOfDetail` (`Enum.ModelLevelOfDetail`: `Automatic`, `StreamingMesh`, `Disabled`, `SLIM`): shows a low-cost imposter mesh for a model whose parts are not streamed in. `SLIM` (2026, "Scalable Lightweight Interactive Models") is for **static** models only ("models that are modified at runtime or play animations are not supported"); keep each LOD model's extents small (~64 studs) and group spatially related parts (one building / one block segment per Model). Use for city blocks and landmarks so the skyline exists beyond the target radius; not for vehicles.
- Remotes + streaming: an instance reference sent in a remote may be `nil`/not yet present on the client. Strategies from the docs: `WaitForChild` with a timeout, `RequestStreamAroundAsync` before firing, or `FindFirstChild` and skip. Prefer sending **data** (ids, positions) rather than instance refs for anything in `Workspace`.
- Client-side patterns: never index `workspace.Foo.Bar` directly in a LocalScript; use `CollectionService` tag signals for per-object setup/teardown; do not block the critical path with un-timed `WaitForChild`; spatial queries on the client only see streamed-in geometry (a client raycast into an unloaded area hits nothing — matters for client-side radar/line-of-sight).
- Server scripts are unaffected: the server always has the whole `Workspace`.
---

## 6. Data: DataStoreService, OrderedDataStore, MemoryStoreService, MessagingService

Sources: [DOCS] `cloud-services/data-stores/{index,error-codes-and-limits,versioning-listing-and-caching,best-practices,player-data-purchasing}.md`, `cloud-services/memory-stores/{index,sorted-map,hash-map,queue,per-partition-limits}.md`, `cloud-services/cross-server-messaging.md`, `reference/engine/classes/{DataStoreService,GlobalDataStore,DataStore,OrderedDataStore,MemoryStore*,MessagingService,DataModel}.yaml`; [WEB] DevForum "Removal of 6s Cool Down for Data Stores" (2023-06-23) https://devforum.roblox.com/t/removal-of-6s-cool-down-for-data-stores/2436230 , "Unifying Data Stores Open Cloud and Game APIs, and Increasing Storage Limits" (2026-07-15, live 2026-07-29) https://devforum.roblox.com/t/unifying-data-stores-open-cloud-and-game-apis-and-increasing-storage-limits/4739240 .

### 6.1 DataStore API (server only; every call yields and can throw → always `pcall`)

```lua
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("PlayerData_v1")          -- (name: string, scope: string = "global", options: DataStoreOptions? )
local ordered = DataStoreService:GetOrderedDataStore("TopArrests_v1") -- (name, scope = "global")
```

| Method | Signature | Returns |
|---|---|---|
| `GetAsync` | `(key: string, options: DataStoreGetOptions?)` | `value: any?, keyInfo: DataStoreKeyInfo?` (both `nil` if missing/deleted) |
| `SetAsync` | `(key: string, value: any, userIds: {number}? , options: DataStoreSetOptions?)` | `version: string` |
| `UpdateAsync` | `(key: string, transform: (current: any?, keyInfo: DataStoreKeyInfo?) -> (any?, {number}?, {[string]: any}?))` | `newValue, keyInfo` |
| `IncrementAsync` | `(key: string, delta: number = 1, userIds: {number}?, options: DataStoreIncrementOptions?)` | new integer value |
| `RemoveAsync` | `(key: string)` | `previousValue, keyInfo` (creates a tombstone version; permanently deleted after 30 days) |
| `DataStore:ListKeysAsync` | `(prefix = "", pageSize = 0, cursor = "", excludeDeleted = false)` | `DataStoreKeyPages` |
| `DataStore:ListVersionsAsync` | `(key, sortDirection = Enum.SortDirection.Ascending, minDate = 0, maxDate = 0, pageSize = 0)` | `DataStoreVersionPages` |
| `DataStore:GetVersionAsync` / `GetVersionAtTimeAsync` | `(key, version: string)` / `(key, timestamp: number)` | `value, keyInfo` |
| `OrderedDataStore:GetSortedAsync` | `(ascending: boolean, pagesize: number, minValue: number?, maxValue: number?)` | `DataStorePages` (page size default 50, **max 100**) |
| `GlobalDataStore:BatchGetAsync` **(2026)** | `(keys: {string})` | `{[key]: {value: any}}`; **ordered data stores only**, ≤100 keys |

- `UpdateAsync` transform: receives the current value (or `nil`), must not yield, may be called multiple times (retries on write conflict), returning `nil` cancels the write. It is the only atomic read-modify-write; use it for all saves that depend on existing data and for session locks. It consumes **both** read and write budget.
- `DataStoreSetOptions`: `Instance.new("DataStoreSetOptions")`, `:SetMetadata({[string]: any})`, `:GetMetadata()`. `DataStoreGetOptions.UseCache: boolean` (default true). `DataStoreKeyInfo`: `.CreatedTime`, `.UpdatedTime` (ms since epoch), `.Version: string`, `:GetUserIds()`, `:GetMetadata()`.
- `GetAsync` results are cached **4 seconds** per `DataStore` object; pass `DataStoreGetOptions` with `UseCache = false` for an authoritative read (e.g. session-lock checks).
- `SetAsync` third arg `userIds` is "highly recommended to assist with GDPR tracking/removal" — always pass `{player.UserId}`. "Metadata definitions must always be updated with a value … otherwise the current value will be lost" (metadata is not sticky: re-send it on every write).
- Values: anything JSON-serialisable (tables with string keys **or** array part, numbers, strings, booleans). No `Instance`, `Vector3`, `CFrame`, `Color3`, `EnumItem`, `buffer`, functions, `NaN`/`inf`, mixed tables, or non-UTF-8 strings ("a single byte greater than 127 will not be valid UTF-8 and the SetAsync attempt will fail"). Serialise to plain tables/strings ourselves.
- `OrderedDataStore`: values must be **integers** (no decimals; store cents/milliseconds); no versioning or metadata; `GetSortedAsync` → `pages:GetCurrentPage()` returns `{ {key: string, value: number}, ... }`; `pages.IsFinished`, `pages:AdvanceToNextPageAsync()` `[Yields]`.
- `GlobalDataStore:OnUpdate` and `DataStore:RemoveVersionAsync` are [DEPR].

### 6.2 Limits (as of the July 2026 unification)

| Limit | Value |
|---|---|
| Data store name / key / scope length | 50 characters each |
| Value size | **4,194,304 characters per key** (measure with `#HttpService:JSONEncode(value)`) |
| Metadata | key ≤ 50 chars, value ≤ 250 chars, total ≤ 300 chars |
| Per-key throughput (all servers, 60 s window) | **read 25 MB/min, write 4 MB/min**; each request rounded up to the next KB |
| Same-key write cooldown | **Removed** (the old "6 seconds between writes to one key" rule was removed 2023-06-23). Per-key throughput + request budgets are what apply now. |
| Experience-level request budget (shared by game servers **and** Open Cloud), per minute | Standard: Read `300 + CCU×40`, Write `300 + CCU×20`, List `300 + CCU×2`, Remove `300 + CCU×40`. Ordered: Read `300 + CCU×40`, Write `300 + CCU×20`, List (`GetSortedAsync`) `300 + CCU×2`, Remove `300 + CCU×40` |
| Per-server default limits, per minute (configurable) | Standard: Read `60 + players×40`, Write `60 + players×40`, List `5 + players×2`, Remove `60 + players×40`. Ordered: Read `60 + players×40`, Write `30 + players×5`, **List `5 + players×2`**, Remove `30 + players×5`. Servers get a one-time startup burst. |
| Throttle queues | 4 queues (Set, Ordered set, Get, Ordered get), **30 requests each**; calls yield while queued; overflow fails with error codes 301–306 |
| Storage | `500 MB + 1 MB × lifetime users` (compressed size of latest versions; do not pre-compress) |
| Versions | superseded versions kept 30 days; latest never expires |

- `DataStoreService:GetRequestBudgetForRequestType(requestType: Enum.DataStoreRequestType): number` — current server budget. Current enum items: `StandardRead`, `StandardWrite`, `StandardList`, `StandardRemove`, `OrderedRead`, `OrderedWrite`, `OrderedList`, `OrderedRemove` (older items `GetAsync`, `SetIncrementAsync`, `UpdateAsync`, `GetSortedAsync`, `SetIncrementSortedAsync`, `OnUpdate`, `ListAsync`, `GetVersionAsync`, `RemoveVersionAsync` still exist in the enum).
- **(2026)** `DataStoreService:SetRateLimitForRequestType(requestType, baseLimit: number, perPlayerLimit: number)` lets a server cap its own share.
- Leaderboard implication: `GetSortedAsync` budget per server is only `5 + players×2` per minute ⇒ refresh global boards at most every 60–120 s per board, cache the page server-side, and replicate to clients via one RemoteEvent/attribute set.

### 6.3 Shutdown and session safety

- `game:BindToClose(fn: (reason: Enum.CloseReason) -> ())` — server waits up to **30 seconds** for all bound functions (run in parallel) before shutting down. Save all players in parallel (`task.spawn` per player, then wait for completion); in Studio, the callback also runs when you stop the session, so keep it fast (skip waits when `RunService:IsStudio()`).
- `Players.PlayerRemoving` fires before the player object is gone; start the final save there. On shutdown both `PlayerRemoving` and `BindToClose` can fire for the same player → make saves idempotent/deduplicated.
- **Session locking** (documented pattern, [DOCS] `player-data-purchasing.md`): route every read/write through `UpdateAsync`; keep a `LockId` (GUID, e.g. `HttpService:GenerateGUID(false)`) + timestamp in the value or key metadata; a server may take the key only if there is no lock, the lock is its own, or the lock is older than the expiry; refresh the lock on every autosave; release it in the final save. If locked by another live server, retry with backoff and, if it never clears, kick the player rather than loading stale data. This prevents the classic dupe: player leaves server A, joins B before A's queued save lands.
- Autosave every 2–5 minutes per player (staggered), exponential backoff on failure, never save if the initial load failed (would overwrite real data with defaults).
- Schema: one key per player (`"Player_" .. userId`) holding a versioned table (`{ v = 3, ... }`), with a migration function per version; keep vehicles/customisation as compact id→table maps to stay far below 4 MB.

### 6.4 Studio, unpublished places, and mocks

- "By default, games tested in Studio can't access data stores" — it needs Studio's **File ⟩ Experience Settings ⟩ Security ⟩ Enable Studio Access to API Services**, and the place must be published. Studio uses the **same production data stores** as live servers ("do not enable this setting for live games" — use a separate test universe).
- Requests in Studio Run mode "are subject to a separate set of static limits".
- Detect and fall back: `local isStudio = RunService:IsStudio()`; wrap `DataStoreService:GetDataStore` and the first `GetAsync` in `pcall`; on failure in Studio, switch to an in-memory mock implementing the same `GetAsync/SetAsync/UpdateAsync/RemoveAsync/GetSortedAsync` surface. `game.PlaceId == 0` / `game.GameId == 0` indicates an unpublished local file. `game.JobId == ""` in Studio. Never silently fall back to mocks on a live server (data loss) — on live failure, retry and block progression saves.
- MemoryStore data **is** isolated between Studio and production; DataStore data is **not**.

### 6.5 OrderedDataStore leaderboards

```lua
local pages = ordered:GetSortedAsync(false, 50)        -- descending, top 50
local top = pages:GetCurrentPage()                     -- { {key = "123456", value = 4210}, ... }
-- write: ordered:SetAsync(tostring(userId), math.floor(score), {userId})  or UpdateAsync to only raise
```

Keys are strings (use `tostring(userId)`), values non-negative integers are safest. Resolve names with `Players:GetNameFromUserIdAsync(userId)` (yields, cache results) or show `DisplayName` for players in-server. Weekly/seasonal boards: put the period in the store name (`"TopArrests_2026W51"`).

### 6.6 MemoryStoreService (low-latency, cross-server, ephemeral)

```lua
local MemoryStoreService = game:GetService("MemoryStoreService")
local map   = MemoryStoreService:GetSortedMap("LiveBoard")            -- :SetAsync(key, value, expiration: number, sortKey: (number|string)?) -> boolean
                                                                       -- :GetAsync(key) -> value, sortKey
                                                                       -- :UpdateAsync(key, transform: (old, oldSortKey) -> (new, newSortKey), expiration)
                                                                       -- :GetRangeAsync(direction: Enum.SortDirection, count: number (max 200), exclusiveLowerBound: {key, sortKey}?, exclusiveUpperBound?) -> { {key, value, sortKey} }
                                                                       -- :RemoveAsync(key), :GetSizeAsync()
local queue = MemoryStoreService:GetQueue("Matchmaking", 30)          -- (name, invisibilityTimeout = 30)
                                                                       -- :AddAsync(value, expiration, priority = 0)
                                                                       -- :ReadAsync(count, allOrNothing = false, waitTimeout = -1) -> items, id
                                                                       -- :RemoveAsync(id), :GetSizeAsync(excludeInvisible = false)
local hash  = MemoryStoreService:GetHashMap("ServerRegistry")         -- :SetAsync(key, value, expiration), :GetAsync(key), :UpdateAsync(key, fn, expiration), :RemoveAsync(key), :ListItemsAsync(count) -> MemoryStoreHashMapPages
local ctr   = MemoryStoreService:GetDistributedCounter("Arrests")     -- (2026) :IncrementAsync(delta, expiration) -> number, :GetAsync() -> number
```

- **Expiration is mandatory, in seconds, max 45 days (3,888,000 s).** Nothing here is durable — persist anything that matters in a DataStore.
- Quotas are per **experience**: memory `64 KB + 1.2 KB × users`; requests `1000 + 120 × CCU` request units/min (`GetRangeAsync`/`ListItemsAsync` cost one unit per returned item; `ReadAsync` costs per item + 1 unit per 2 s of waiting). Per-partition throttling starts around 30,000 units/min (a sorted map or queue lives on one partition); hash-map per-key ≈ 5,000 writes / 15,000 reads per minute.
- Sizes: key ≤ 128 chars, value ≤ 32 KB; one sorted map/queue ≤ 1,000,000 items and ≤ 100 MB.
- Sorted-map leaderboard: key = userId string, `sortKey` = score, value = small table (`{name, vehicle}`); read top N with `GetRangeAsync(Enum.SortDirection.Descending, 100)`. Good for "live this hour/day" boards updated every few seconds across servers; rebuildable from DataStore truth.
- Queue matchmaking: one coordinator server `ReadAsync`s (items become invisible for `invisibilityTimeout`), then `RemoveAsync(id)` after successfully creating a match, otherwise items reappear.
- All methods yield and throw on throttle (`TotalRequestsOverLimit`, `PartitionRequestsOverLimit`, `TotalMemoryOverLimit`, …) → `pcall` + backoff.

### 6.7 MessagingService (cross-server pub/sub, best-effort, ~1–2 s)

`MessagingService:PublishAsync(topic: string, message: any)` `[Yields]`; `MessagingService:SubscribeAsync(topic: string, callback: (msg: {Data: any, Sent: number}) -> ()): RBXScriptConnection` `[Yields]`. Limits: topic 1–80 chars; **message ≤ 1 kB**; send `600 + 240 × players` per minute per server; receive `40 + 80 × servers` per topic per minute and `400 + 200 × servers` for the whole game; subscriptions `20 + 8 × players` per server; 240 subscribe requests/min per server. Delivery is not guaranteed and does not work to/from Studio sessions in a meaningful way (UNVERIFIED) — use for announcements ("city-wide pursuit event starting"), never for state that must not be lost.

---

## 7. Monetization

Sources: [DOCS] `production/monetization/{developer-products,passes,subscriptions,private-servers,paid-random-items,roblox-plus,engagement-based-payouts,immersive-ads}.md`, `production/promotion/rewarded-video-ads.md`, `reference/engine/classes/{MarketplaceService,PolicyService,AdService}.yaml`; [DUMP].

### 7.1 MarketplaceService — current API surface

**(2025–26) renames — old names are [DEPR] but still present:** `GetProductInfo` → **`GetProductInfoAsync`**, `PlayerOwnsAsset` → `PlayerOwnsAssetAsync`, `PlayerOwnsBundle` → `PlayerOwnsBundleAsync`, `PromptPremiumPurchase` → `PromptRobloxSubscriptionPurchase`. (Several guide pages still show `GetProductInfo`; write the `Async` name.)

| Member | Signature | Notes |
|---|---|---|
| `PromptProductPurchase` | `(player: Player, productId: number, equipIfPurchased: boolean = true, currencyType: Enum.CurrencyType = Default)` | developer product (repeatable); fire from client or server; no return value |
| `PromptGamePassPurchase` | `(player: Player, gamePassId: number)` | |
| `PromptPurchase` | `(player, assetId, equipIfPurchased = true, currencyType = Default)` | catalog assets |
| `PromptSubscriptionPurchase` | `(user: Player, subscriptionId: string)` | subscription ids are strings like `"EXP-123…"` |
| `PromptVIPServerPurchase` | `(player: Player)` | (2026) in-game private-server purchase prompt |
| `PromptBulkPurchase` | `(player, lineItems: {…}, options: {…})` | avatar items |
| `UserOwnsGamePassAsync` | `(userId: number, gamePassId: number): boolean` `[Yields]` | cached; true during a free trial |
| **`GetPassOwnershipAsync`** (2026) | `(user: Player, gamePassId: number): {Owned: boolean, Active: boolean, StartTime?, EndTime?}` `[Yields]` | `Owned` = purchased; `Active` = purchased **or** in free trial |
| `GetProductInfoAsync` | `(assetId: number, infoType: Enum.InfoType = Asset): {…}` `[Yields]` | `Enum.InfoType`: `Asset`, `Product`, `GamePass`, `Subscription`, `Bundle`. Throws if the id does not exist. Keys include `Name`, `Description`, `PriceInRobux`, `UserBasePriceInRobux`, `PriceDiscountDetails`, `ProductId`, `ProductType`, `Created`, `Updated`, `IconImageAssetId`, `IsForSale` … |
| `GetUserSubscriptionStatusAsync` | `(user: Player, subscriptionId: string): {IsSubscribed: boolean, IsRenewing: boolean}` `[Yields]` | server |
| `GetUserSubscriptionDetailsAsync`, `GetUserSubscriptionPaymentHistoryAsync`, `GetSubscriptionProductInfoAsync`, `PromptCancelSubscription` | | |
| `GetDeveloperProductsAsync` | `(): Pages` `[Yields]` | lists this universe's products |
| `RankProductsAsync`, `RecommendTopProductsAsync`, `GetUsersPriceLevelsAsync`, `OpenShop(player)` | | (2026) personalised store helpers; strict rate limits |
| **`ProcessReceipt`** (callback) | `(receiptInfo: {…}) -> Enum.ProductPurchaseDecision` | see below |
| **`BindReceiptHandler`** (2026) | `(transactionType: Enum.ReceiptType, handler: (receiptInfo) -> Enum.ReceiptDecision, filter: {number}?): RBXScriptConnection` | `Enum.ReceiptType`: `DeveloperProduct`, `RobuxTransferSender`, `RobuxTransferReceiver`. Bound handlers take precedence; unmatched product receipts fall through to `ProcessReceipt`. Returns `Enum.ReceiptDecision.Processed` / `NotProcessedYet`. |

Events: `PromptGamePassPurchaseFinished(player: Player, gamePassId: number, wasPurchased: boolean)`; `PromptProductPurchaseFinished(userId: number, productId: number, isPurchased: boolean)` (**never** grant from this — "does not mean that a user has successfully purchased an item"); `PromptPurchaseFinished(player, assetId, isPurchased)`; `PromptSubscriptionPurchaseFinished(user: Player, subscriptionId: string, didTryPurchasing: boolean)`; `Players.UserSubscriptionStatusChanged(user: Player, subscriptionId: string)`.

### 7.2 `ProcessReceipt` contract

```lua
-- One Script in ServerScriptService; set exactly once; handles ALL developer products.
MarketplaceService.ProcessReceipt = function(receiptInfo): Enum.ProductPurchaseDecision
	-- receiptInfo.PurchaseId: string            unique per purchase  -> idempotency key
	-- receiptInfo.PlayerId: number              buyer UserId
	-- receiptInfo.ProductId: number
	-- receiptInfo.PlaceIdWherePurchased: number
	-- receiptInfo.CurrencySpent: number         actual Robux paid (may differ per user: price optimisation / Plus discount)
	-- receiptInfo.CurrencyType: Enum.CurrencyType   (always Robux)
	-- receiptInfo.ProductPurchaseChannel: Enum.ProductPurchaseChannel   InExperience | ExperienceDetailsPage | AdReward | CommerceProduct
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	-- 1) inside the player's session-locked profile: if PurchaseId already recorded -> PurchaseGranted
	-- 2) grant, record PurchaseId in the same saved profile, SAVE successfully
	-- 3) only then:
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
```

Documented guarantees/limits ([DOCS] `MarketplaceService.yaml`):

- Called for all unresolved purchases when: a purchase completes, a successful purchase prompt appears, **or the user joins a server**. No time-based retry: after `NotProcessedYet` it is called again only on the user's next purchase or next join.
- No timeout: the callback may yield as long as the server runs.
- If **no** callback is set, receipts are auto-acknowledged (purchase lost).
- Can run on **two servers at once** for the same purchase if the user hops servers before it returns ⇒ grant must be idempotent on `PurchaseId` inside the session-locked data key.
- Returning `PurchaseGranted` can still fail to be recorded → the same receipt may come again ⇒ idempotency again.
- Multiple pending purchases arrive in nondeterministic order. The user must be in the server for the callback to be invoked.
- Products can be bought **outside the game** (experience details page "Store" tab, homepage surfaces) — the receipt arrives on next join with `ProductPurchaseChannel = ExperienceDetailsPage`. Roblox audits `ProcessReceipt` correctness for Listed products.
- A rewarded-video reward arrives through the same receipt path with channel `AdReward`.
- Developer product price: **min 1 Robux, max 1,000,000,000 Robux**. Cross-game product/pass sales were disabled starting 2026-05-30.

### 7.3 Passes (and the Dec 2026 free-trial change)

- Check with `UserOwnsGamePassAsync(userId, passId)` on the server (cached per server; cache is updated when `PromptGamePassPurchaseFinished` fires for that player). `pcall` it.
- **(2026-12-02) Pass free trials:** creators can enable a one-session free trial per pass (off by default for new passes). During a trial `UserOwnsGamePassAsync` returns **true**, `PromptGamePassPurchaseFinished` fires with `wasPurchased = true` when the trial *starts*, and **no event fires when it ends**. Consequences for our code even if we never enable trials (ownership can also end by refund):
  - never persist "owns pass" or anything permanent derived from it; apply pass benefits at runtime from a live check;
  - before granting anything permanent (one-time bonus cash, permanent vehicle unlock), call `GetPassOwnershipAsync(player, passId)` and require `Owned == true`;
  - re-check ownership when access matters instead of caching for the session.
- Pass price floor: UNVERIFIED in current docs (the pass page does not state a minimum); developer products state 1 Robux.

### 7.4 Subscriptions, Roblox Plus, private servers, payouts

- Experience subscriptions: auto-renewing monthly (`Enum.SubscriptionPeriod.Month`), single-tier (no mutually exclusive tiers), priced in **Robux (≥ 49 R$)** or local currency (US$2.99 / 4.99 / 7.99 / 9.99 / 14.99 tiers). Check `PolicyService` `IsEligibleToPurchaseSubscription` before showing; grant benefits from `GetUserSubscriptionStatusAsync().IsSubscribed` (server, `pcall`), react to `Players.UserSubscriptionStatusChanged`. Do not direct users to buy on another platform; do not gate paid benefits behind extra tasks.
- **Roblox Plus (2026)** is the platform subscription described in current docs (10% → 20% discount on eligible purchases covered by Roblox, free paid private servers, etc.). `MarketplaceService:PromptRobloxSubscriptionPurchase(user)` / `GetRobloxSubscriptionDetailsAsync(user)` exist. `Player.MembershipType` (`Enum.MembershipType.Premium`) and `Players.PlayerMembershipChanged` still exist for Premium.
- **Premium engagement-based payouts: deprecated effective 2025-07-24**, replaced by the Creator Rewards program ([DOCS] `engagement-based-payouts.md`, `creator-rewards.md`). Do not design around Premium payouts.
- Private (VIP) servers: configured in Creator Hub (free or Robux-priced; cannot be combined with paid access; changing the price cancels active subscriptions; Plus subscribers get paid private servers free and the creator is compensated by time). Detect in-game: `game.PrivateServerId ~= ""` (private **or** reserved server) and `game.PrivateServerOwnerId ~= 0` (VIP server; owner's UserId) — reserved servers have `PrivateServerOwnerId == 0`.

### 7.5 PolicyService

`PolicyService:GetPolicyInfoForPlayerAsync(player: Player): {…}` `[Yields]`, `pcall` it (can fail early in a session). Fields ([DOCS]): `AreAdsAllowed`, `ArePaidRandomItemsRestricted`, `IsContentSharingAllowed`, `IsEligibleToPurchaseCommerceProduct`, `IsEligibleToPurchaseSubscription`, `IsPaidItemTradingAllowed`, `IsPhotoToAvatarAllowed`, `IsSubjectToChinaPolicies`, `IsEndlessContentLoadAllowed`, `IsEndlessContentAutoplayAllowed`, and `AllowedExternalLinkReferences` (**legacy: "always returns an empty array"** — do not build social-link UI on it).

### 7.6 Rules that constrain what we sell

- **Paid random items** (crates, spins bought with Robux or with currency purchasable with Robux): must disclose **all outcomes and exact numerical odds** before purchase (percentages summing to 100%; an "(i)" icon alone is not sufficient — needs a word like "Info"/"Details"); must be hidden/disabled for players where `ArePaidRandomItemsRestricted` is true; update odds when outcomes are exhausted. Simplest compliant design: no paid randomness.
- Trading of paid items requires `IsPaidItemTradingAllowed`.
- Rewards from rewarded ads must be developer products (not Robux).
- No pay-to-win is our own design rule, not a platform rule.

### 7.7 Ads

- **Rewarded video** (`AdService`): client checks `AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)` (returns a table with an `Enum.AdAvailabilityResult`: `IsAvailable`, `DeviceIneligible`, `ExperienceIneligible`, `InternalError`, `NoFill`, `PlayerIneligible`, `PublisherIneligible`) right before showing the button; server does `local reward = AdService:CreateAdRewardFromDevProductId(devProductId)` then `AdService:ShowRewardedVideoAdAsync(player, reward, placementId?)` → `Enum.ShowAdResult` (`ShowCompleted`, `AdNotReady`, `AdAlreadyShowing`, `InternalError`, `ShowInterrupted`, `InsufficientMemory`); the reward is granted via the normal receipt handler. Ads are 6–30 s full-screen; "shouldn't negatively impact the user's character" (only offer when parked/in the station). Eligibility: creator 13+, ID-verified, public game with ≥ 2,000 unique visitors/month, enabled under Creator Hub ⟩ Monetization ⟩ Ads.
- **Immersive ads** (`AdGui` billboards, `AdPortal`): require public game, 13+, ID verification + 2FA, completed maturity questionnaire, 2,000 monthly unique visitors; respect `AreAdsAllowed` per player. Fits city billboards well later; nothing to code beyond placing `AdGui` parts and a fallback image.

---

## 8. AnalyticsService

Sources: [DOCS] `production/analytics/{event-types,custom-events,economy-events,funnel-events,journey-events,custom-fields}.md`, `reference/engine/classes/AnalyticsService.yaml`; [DUMP].

**Server-only, published games only** ("Events can't be sent from the client or Studio"). Methods do not yield and return nothing; guard with `RunService:IsStudio()` to avoid noise. Charts take up to ~24 h to appear.

```lua
local AnalyticsService = game:GetService("AnalyticsService")

AnalyticsService:LogOnboardingFunnelStepEvent(player, 1, "Spawned in station")
--  (player: Player, step: number, stepName: string = "", customFields: {[string]: string}? )

AnalyticsService:LogFunnelStepEvent(player, "FirstPursuit", sessionId, 2, "Lights on")
--  (player: Player, funnelName: string, funnelSessionId: string = "", step: number = 1, stepName: string = "", customFields?)

AnalyticsService:LogEconomyEvent(player, Enum.AnalyticsEconomyFlowType.Source, "Cash", 250, newBalance,
	Enum.AnalyticsEconomyTransactionType.Gameplay.Name, "pursuit_reward")
--  (player: Player, flowType: Enum.AnalyticsEconomyFlowType, currencyType: string, amount: number, endingBalance: number,
--   transactionType: string, itemSku: string = "", customFields?)

AnalyticsService:LogProgressionEvent(player, "Rank", Enum.AnalyticsProgressionType.Complete, 3, "Sergeant")
--  (player: Player, progressionPathName: string, status: Enum.AnalyticsProgressionType, level: number, levelName: string = "", customFields?)

AnalyticsService:LogCustomEvent(player, "PursuitEnded", durationSeconds, {
	[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = "Outcome - Caught",
})
--  (player: Player, eventName: string, value: number = 1, customFields?)
```

- Enums: `Enum.AnalyticsEconomyFlowType` = `Sink`, `Source`. `Enum.AnalyticsEconomyTransactionType` = `IAP`, `Shop`, `Gameplay`, `ContextualPurchase`, `TimedReward`, `Onboarding` — **`transactionType` is a `string` parameter: pass `.Name`**, not the EnumItem. `Enum.AnalyticsProgressionType` = `Custom`, `Start`, `Fail`, `Complete`. `Enum.AnalyticsCustomFieldKeys` = `CustomField01`, `CustomField02`, `CustomField03` (use `.Name` as the dictionary key; **values must be strings**).
- Also present: `LogProgressionStartEvent/CompleteEvent/FailEvent(player, progressionPathName, level, levelName?, customFields?)` (convenience wrappers; "does not currently display in any Roblox-provided charts"), **(2026)** `LogJourneyEvent(player, journeyName: string, nodeName: string, journeySessionId: string = "", customFields?)` (non-linear paths, Sankey chart; names cannot contain `,` `"` `'` or newlines; node names cannot start with `__`), **(2026)** `GetPlayerSegmentsAsync(player)` `[Yields]` (coarse player segments; server only).
- `amount` must be positive, `endingBalance` ≥ 0. `step` 1–100; funnels start at step 1; skipped onboarding steps are treated as completed; a repeated step in the same funnel session is ignored; `funnelSessionId` is only needed for recurring funnels (e.g. one per pursuit: `HttpService:GenerateGUID(false)`).
- Deprecated: `FireCustomEvent`, `FireEvent`, `FireInGameEconomyEvent`, `FireLogEvent`, `FirePlayerProgressionEvent`.
- Limits ([DOCS] `event-types.md`; reset daily): global **`120 + 20 × CCU` requests/minute**; 3 custom fields (8,000 combined values, then "Other"); economy currency/"resource types": **10** per the limits table (the `LogEconomyEvent` parameter doc says 5 — design for ≤ 5); `transactionType` values beyond 20 and `itemSku` beyond 100 are grouped as "Other"; **10 funnels**, 100 steps each; **100 custom event names**. Prefer one event name + custom fields over many event names; batch counts into `value`.
---

## 9. Audio

Sources: [DOCS] `audio/{index,objects,assets,effects}.md`, `tutorials/use-case-tutorials/audio/add-text-to-speech.md`, `projects/assets/privacy.md`, `cloud-services/extended-services.md`, `reference/engine/classes/{AudioPlayer,AudioEmitter,AudioListener,AudioDeviceOutput,Wire,AudioTextToSpeech,AudioSpeechToText,AudioStreamWriter,AudioStreamReader,AudioRecorder,AudioTremolo,Sound,SoundService}.yaml`; [DUMP]; [MANIFEST]; [WEB] DevForum "Text-to-Speech API Full Release" (2025-10-09, updated 2026-08-11) https://devforum.roblox.com/t/build-more-immersive-experiences-text-to-speech-api-full-release/3986607 , "[Studio Beta] Text-to-Speech Asset Creation Support in Lua" (2026-10-22) https://devforum.roblox.com/t/studio-beta-text-to-speech-asset-creation-support-in-lua/4950480 ; Creator Store search API `https://apis.roblox.com/toolbox-service/v2/assets:search` (queried 2026-12-21).

### 9.1 Which system

The docs state: "`Sound`, `SoundGroup`, and `SoundEffect` objects are now **discouraged** in favor of the more robust functionality of audio objects." They are not tagged Deprecated in the dump and still work. **Use the Audio API (`AudioPlayer` + `Wire` graph) for all new work**; keep a thin wrapper so a `Sound` fallback is possible.

### 9.2 Audio API objects (pins are named strings; default `Wire.SourceName = "Output"`, `Wire.TargetName = "Input"`)

| Class | Pins | Properties / methods |
|---|---|---|
| **`AudioPlayer`** | out `Output` | `Asset: ContentId` (**the property is `Asset`**, e.g. `"rbxassetid://123"`; `AssetId` is hidden + [DEPR]; Studio UI steps in the guide still say "AssetID"), `AudioContent: Content`, `Volume` (0–10, default 1), `PlaybackSpeed` (0–20; also changes pitch), `Looping: boolean`, `TimePosition`, `TimeLength [RO]`, `IsPlaying [RO, replicates]`, `IsReady [RO]`, `AutoLoad` (load on assign; else on first play), `AutoPlay`, `PlaybackRegion: NumberRange`, `LoopRegion: NumberRange`. Methods: `:Play(atTime: number?)`, `:Stop(atTime: number?)` (**Stop keeps `TimePosition`** — it is a pause; set `TimePosition = 0` to rewind), `:Cancel(actionId)`, `:GetWaveformAsync(timeRange: NumberRange, samples: number)`. Events: `Ended()`, `Looped()`. `Play`/`Stop` called on the server replicate to clients. |
| **`AudioEmitter`** | in `Input` | 3D speaker at its parent's position (parent to a `BasePart`/`Attachment`; or `PositionType = Enum.EmitterPositionType.Instance` + `PositionInstance`). `DistanceAttenuationMode: Enum.DistanceAttenuationMode` (`Custom` default; `Inverse`, `InverseTapered`, `Linear`, `LinearSquared`) with `DistanceAttenuationBounds: NumberRange` (default 4–10000) for the presets; `:SetDistanceAttenuation({[distance]: volume0to1})` (≤ 400 points; used only in `Custom` mode), `:SetAngleAttenuation({[angle0to180]: volume})`, `AudioInteractionGroup: string` (emitter is heard only by listeners with the same group), `AcousticSimulationEnabled`, `:GetAudibilityFor(listener)`. |
| **`AudioListener`** | out `Output` | 3D microphone at its parent (camera/character). Same attenuation/group members. |
| **`AudioDeviceOutput`** | in `Input` | Speakers. `Player: Player?` (nil ⇒ everyone hears it when created on the server). |
| **`Wire`** | — | `SourceInstance`, `TargetInstance`, `SourceName = "Output"`, `TargetName = "Input"`, `Connected [RO]`. One wire per connection; many wires may fan in/out. |
| Effects (in `Input` → out `Output`, all have `Bypass: boolean`) | | `AudioFader` (`Volume`), `AudioEqualizer` (`LowGain`, `MidGain`, `HighGain` dB, `MidRange: NumberRange`), `AudioFilter` (`FilterType: Enum.AudioFilterType` = `Peak`, `LowShelf`, `HighShelf`, `Lowpass6dB`, `Lowpass12dB`, `Lowpass24dB`, `Lowpass48dB`, `Highpass12dB`, `Highpass24dB`, `Highpass48dB`, `Bandpass`, `Notch`; `Frequency` Hz, `Q`, `Gain` dB; `:GetGainAt(freq)`), `AudioDistortion` (`Level`), `AudioCompressor` (`Threshold`, `Ratio`, `Attack`, `Release`, `MakeupGain`; extra `Sidechain` input pin), `AudioLimiter` (`MaxLevel`, `Release`), `AudioGate` (`Threshold: NumberRange`, `Attack`, `Release`), `AudioReverb` (`DecayTime`, `DryLevel`, `WetLevel`, `Density`, `Diffusion`, …), `AudioEcho` (`DelayTime`, `Feedback`, `DryLevel`, `WetLevel`, `RampTime`), `AudioPitchShifter` (`Pitch` ratio, `WindowSize: Enum.AudioWindowSize`), `AudioChorus`/`AudioFlanger` (`Depth`, `Mix`, `Rate`), **`AudioTremolo`** (2026: `Frequency` 0.1–20 Hz, `Depth`, `Duty`, `Shape`, `Skew`, `Square`) |
| `AudioAnalyzer` | in `Input` | `PeakLevel [RO]`, `RmsLevel [RO]`, `:GetSpectrum()`, `SpectrumEnabled`, `WindowSize` |
| `AudioChannelMixer` / `AudioChannelSplitter` | multi | `Layout: Enum.AudioChannelLayout` |
| `AudioDeviceInput` | out `Output` | microphone (voice chat); `Player`, `Muted`, `Volume`, `AccessType`, `:SetUserIdAccessList()` |

Minimal graphs:

```lua
-- 2D (UI, radio, music): AudioPlayer -> AudioDeviceOutput
local player = Instance.new("AudioPlayer");  player.Asset = "rbxassetid://15675059323"
local out = Instance.new("AudioDeviceOutput")
local wire = Instance.new("Wire"); wire.SourceInstance = player; wire.TargetInstance = out
player.Parent, out.Parent, wire.Parent = SoundService, SoundService, SoundService
player:Play()

-- 3D (engine/siren on a moving car): AudioPlayer -> AudioEmitter (child of a car part) ... AudioListener -> AudioDeviceOutput
local engine = Instance.new("AudioPlayer"); engine.Asset = ENGINE_LOOP; engine.Looping = true
local emitter = Instance.new("AudioEmitter")
emitter.DistanceAttenuationMode = Enum.DistanceAttenuationMode.InverseTapered
emitter.DistanceAttenuationBounds = NumberRange.new(15, 400)
local w = Instance.new("Wire"); w.SourceInstance = engine; w.TargetInstance = emitter
engine.Parent, emitter.Parent, w.Parent = chassis, chassis, chassis   -- emitter position = chassis position, follows it automatically
engine:Play()
-- per frame: engine.PlaybackSpeed = 0.6 + rpm01 * 1.4; engine.Volume = 0.4 + throttle01 * 0.6
```

- **Listener:** `SoundService.DefaultListenerLocation` (`Enum.ListenerLocation`: `Default`, `None`, `Character`, `Camera`). Per the guide, `Default` only auto-creates a listener "in experiences that enable voice chat"; with `Character` or `Camera` "the engine automatically creates an `AudioDeviceOutput` under `SoundService` at runtime" and wires an `AudioListener` to it. **Set `DefaultListenerLocation = Camera` in the project file**, otherwise emitters may be silent. (This property is edit-time configuration; set it in `default.project.json`.)
- Positional behaviour from a moving car: the emitter (or legacy `Sound`) simply follows its parent part every frame; panning + distance attenuation are automatic. **Doppler:** legacy `Sound` has engine Doppler (`SoundService.DopplerScale`, `DistanceFactor`); the `AudioEmitter` docs mention no Doppler — assume none and, if wanted, fake it by scaling `PlaybackSpeed` with radial relative velocity (UNVERIFIED either way).
- Acoustic simulation (occlusion/diffraction/reverb; 2026): `SoundService.AcousticSimulationEnabled` (default false) + per-emitter/listener `AcousticSimulationEnabled`, per-part `BasePart.AudioCanCollide`, `PhysicalProperties.AcousticAbsorption`. Optional polish; costs CPU.
- Run vehicle audio graphs **on each client** (create instances locally) so pitch follows local frame rate; drive them from replicated state (rpm/throttle attributes). Server-created `AudioPlayer`s replicate play/stop state but per-frame `PlaybackSpeed` writes from the server would be network traffic.
- `SoundService:GetMixerTime()` + `Play(atTime)` gives sample-accurate scheduling (siren phase alternation, beeps).

### 9.3 Text-to-speech — `AudioTextToSpeech` (dispatcher voice)

**Status: Full Release since 2025-10-09** (beta 2025-06-30); multilingual voices added 2026-02/08; automatic translation added 2026-10. Free baseline; more via Extended Services.

| Member | Details |
|---|---|
| `Text: string` | **max 300 characters** per request; split longer lines |
| `VoiceId: string` | a **string** (`"1"`, not `1`); dump default is `""` → always set it. Voices: `1` British male, `2` British female, `3` US male #1, `4` US female #1, `5` US male #2, `6` US female #2, `7` Australian male, `8` Australian female, `9` Retro voice #1, `10` Retro voice #2, `11` Host voice; `101`/`102` Spanish m/f, `201`/`202` German, `301`/`302` Italian, `401`/`402` French, `501`/`502` Chinese (Mandarin), `601`/`602` Hindi, `701`/`702` Japanese, `801`/`802` Arabic, `901`/`902` Korean, `1001`/`1002` Portuguese |
| `Pitch: number` | semitones, −12..12 (independent of speed) |
| `Speed: number` | 0.5..2.0 (independent of pitch) |
| `PlaybackSpeed: number` | 0..20, resampling (changes pitch) |
| `Volume: number` | 0..3 |
| `AutoLocalize: boolean` | **default true**: text is auto-translated to the player's language and routed to a matching-gender voice (11 languages). Set **false** for fixed English radio chatter/call signs. |
| `Looping`, `TimePosition`, `TimeLength [RO]`, `IsLoaded [RO]`, `IsPlaying [RO, replicates]` | |
| `:LoadAsync(): Enum.AssetFetchStatus` `[Yields]` | generates the speech; `Success` / `Failure` |
| `:Play()`, `:Pause()`, `:Unload()`, `:GetWaveformAsync(timeRange, samples)` | there is **no `:Stop()`**; `Play`/`Pause` replicate server→client |
| Events `Ended()`, `Looped()` | |
| Pin | out `Output` only → wire it like an `AudioPlayer` (to `AudioDeviceOutput` for radio, or through `AudioFilter` Bandpass + `AudioDistortion` for a radio effect) |

- **Rate limits:** `1 + 6 × CCU` requests per minute **per experience**, plus a client-side throttle of **4 requests/second per user**. With 1 CCU that is 7 lines/minute for the whole game — cache and reuse: prefer a small fixed phrase set, generate once per client (`LoadAsync`), keep the instance and replay it.
- The official tutorial drives it from a **LocalScript** (set `Text`, `Play()`, `Ended:Wait()`); doing TTS on the client means each client spends budget — for identical lines for everyone, a server-side instance that replicates play state is cheaper in requests but UNVERIFIED for latency.
- **Moderation:** "All text input is passed through text filters and generated audio is also proactively moderated"; on a violation "the API will return an error and no audio will be generated". Real-time `AudioTextToSpeech`: creator is not held responsible unless intentionally generating violating content. **Do not feed raw player-typed text** (names, plates) without `TextService` filtering; avoid speaking usernames at all.
- Using TTS does not change the maturity rating by itself.
- **Reusable assets instead of runtime TTS:** `AssetService:CreateAssetAsync(audioTextToSpeechInstance, Enum.AssetType.Audio, {})` → `Enum.CreateAssetResult, assetId` creates a permanent audio asset from `Text`/`VoiceId`/`Pitch`/`Speed` (Studio Beta 2026-10-22; asset creation APIs went full release for plugins/MCP/Open Cloud Luau execution 2026-12-16; counts against the audio upload quota; moderation actions hit the owning account). This is the best route for the fixed dispatcher phrase library: generate once offline, then play with plain `AudioPlayer`s — no runtime rate limit, no latency.
- `AudioSpeechToText` exists (Full Release 2026-02-12; `Enabled`, `Text`, `VoiceDetected [RO]`; needs `VoiceChatService.UseAudioApi` and an `AudioDeviceInput`) — voice-command input, not needed for v1.

### 9.4 Tone generators / procedural audio — **none usable in live games**

- No `AudioTone`, `AudioOscillator` or noise-source class exists in the dump (v0.751).
- `AudioStreamWriter` (`:Write({buffer per channel}): number`, `:Space(): number`, `Layout`, `SampleRate` = 48000 [RO], `SampleFormat` = `Float32` [RO], `WindowSize`) is exactly a procedural PCM source, **but the docs say it "can only be used in Roblox Studio and cannot be used in Team Create sessions"**; same for `AudioStreamReader`. Do not ship code depending on it.
- `AudioRecorder`: "in development and is not available yet".
- `AudioWindSynthesizer` (`Profile: Enum.WindSoundProfile` = `Turbulence`, `Whistle`, `Foliage`; `Volume`, `Enabled`, `PositionType`) is in the dump, tagged NotBrowsable, with **no documentation page** — UNVERIFIED/unsupported; could give free wind noise later.
- Practical consequence: sirens and engines must be **audio assets** (uploaded loops), shaped at runtime with `PlaybackSpeed`, `AudioPitchShifter`, `AudioFilter`, `AudioTremolo`, `AudioDistortion`. A wail/yelp siren can be built from one short steady tone loop by sweeping `PlaybackSpeed` in script; an engine from 2–3 rpm-band loops cross-faded with `AudioFader`s.

### 9.5 Legacy `Sound` (fallback reference)

- `Sound`: `SoundId: ContentId`, `Volume` (0–10, default 0.5), `PlaybackSpeed` (default 1), `Looped`, `Playing`, `TimePosition`, `TimeLength [RO]`, `IsLoaded [RO]`, `RollOffMode: Enum.RollOffMode` (`Inverse` default, `Linear`, `LinearSquare`, `InverseTapered`), `RollOffMinDistance` (10), `RollOffMaxDistance` (10000), `PlayOnRemove`, `SoundGroup`, `PlaybackLoudness [RO]`, `PlaybackRegion`, `LoopRegion`, `PlaybackRegionsEnabled`. Methods `:Play()`, `:Pause()`, `:Resume()`, `:Stop()`. Events `Ended(soundId)`, `Loaded(soundId)`, `DidLoop(soundId, n)`, `Played`, `Paused`, `Resumed`, `Stopped`. Deprecated aliases: `Pitch` → `PlaybackSpeed`, `MaxDistance`/`MinDistance`/`EmitterSize`.
- 3D when parented to a `BasePart` or `Attachment`; 2D when parented elsewhere (`SoundService`, a `ScreenGui`, …).
- `SoundGroup.Volume` (default 0.5) for mix buses; effects as children of a `Sound`/`SoundGroup`: `EqualizerSoundEffect` (`LowGain`, `MidGain`, `HighGain`), `DistortionSoundEffect` (`Level`), `PitchShiftSoundEffect` (`Octave`), `ReverbSoundEffect`, `EchoSoundEffect`, `ChorusSoundEffect`, `FlangeSoundEffect`, `TremoloSoundEffect`, `CompressorSoundEffect`.
- `SoundService:PlayLocalSound(sound)` plays a copy for the calling client only. `SoundService.RespectFilteringEnabled`: when true, a `LocalScript` calling `Sound:Play()` only plays on that client; when false other clients hear it too. The docs say the default is true while the dump's default value reads false — **set it to `true` explicitly in the project file**.

### 9.6 Audio assets: permissions, limits, quotas

- Import requirements: `.mp3`, `.ogg`, `.wav` or `.flac`; **< 20 MB and ≤ 7 minutes**; sample rate ≤ 48 kHz; mono / stereo / 3.0 / 5.1; you must hold the rights.
- Quota: **2,000 audio uploads per 30 days if ID-verified, 100 if not**; free. Upload via Asset Manager, Creator Dashboard, or Open Cloud Assets API (§16). Every upload is moderated before it is audible to others.
- Privacy: uploaded audio is private to the uploader — "initially the only one who can view and use private audio assets"; you grant use to specific experiences/friends (Creator Dashboard asset permissions; granting to a game is permanent). The Asset Privacy opt-in toggle only concerns Images/Decals/Meshes; audio has its own (private) default. **An experience can only play audio it has permission for** — otherwise the asset fails to load (error in Output; silent in production). Upload under the same user/group that owns the experience, or grant the universe explicitly.
- Creator Store audio is described as "free-to-use … made by Roblox and the Roblox community" incl. 100,000+ licensed SFX/music tracks. Roblox-account uploads (creator userId 1) are the safest "usable anywhere" set. Whether an arbitrary third-party Creator Store audio id loads in our experience without an explicit grant is UNVERIFIED — test `AudioPlayer.IsReady` per asset.

### 9.7 Sounds usable without uploading anything

**Built-in client files** ([MANIFEST], Studio build 0.751 `content/sounds/`; the classic `.wav` set such as `electronicpingshort.wav`, `button.wav`, `clickfast.wav` is **no longer shipped** — only these 11 exist):

`rbxasset://sounds/action_falling.ogg`, `rbxasset://sounds/action_footsteps_plastic.mp3`, `rbxasset://sounds/action_get_up.mp3`, `rbxasset://sounds/action_jump.mp3`, `rbxasset://sounds/action_jump_land.mp3`, `rbxasset://sounds/action_swim.mp3`, `rbxasset://sounds/impact_explosion_03.mp3`, `rbxasset://sounds/impact_water.mp3`, `rbxasset://sounds/oof.ogg`, `rbxasset://sounds/ouch.ogg`, `rbxasset://sounds/volume_slider.ogg`.

(These are character/default-script sounds; `impact_explosion_03.mp3` and `volume_slider.ogg` are the only ones remotely useful to us. Presence in the mobile/console player packages is UNVERIFIED but they are used by default character scripts.)

**Roblox-account Creator Store audio** (creator = Roblox, userId 1; verified to exist via the store search API on 2026-12-21; use as `"rbxassetid://<id>"`):

| Use | Asset ids |
|---|---|
| UI clicks | `15675059323` Roblox_UI_Bright_Click, `15675032796` Roblox_UI_Small_Click, `12221967` button.wav, `12221976` clickfast.wav |
| UI motion | `15674975792` Whoosh_03, `15675028888` Whoosh_02, `15675012262` Whoosh_04, `15675046931` Sweep, `15675037413` Paper_Swipe, `12222200` swoosh.wav |
| UI feedback | `15675043410` Tonal_Stinger, `15675055424` Cute_Pop, `15675085146` Indicator, `15675075163` Delete, `17208361335` Notification High, `17208372272` Notification Low, `12222253` victory.wav |
| Misc | `3149249837` Cannon_Explode (impact), `9118934517` Servo Motor 11 (SFX), `1516791621` Rain Effect (59 s), `12222019` HalloweenLightning.wav, `12222030` HalloweenThunder.wav |

Searches of Roblox-account audio for `engine`, `car`, `vehicle`, `police`, `siren`, `alarm`, `horn`, `beep`, `radio`, `static`, `wind`, `traffic`, `city` returned **zero** results. So: **no first-party engine or siren audio exists** — these must be community Creator Store assets (permission/licensing risk) or our own uploads (recommended: synthesise loops offline, upload via Open Cloud).

---

## 10. Input and camera

Sources: [DOCS] `input/{index,input-action-system,gamepad,mobile,mouse-and-keyboard}.md`, `includes/default-bindings.md`, `reference/engine/classes/{InputAction,InputBinding,InputContext,InputActionLabel,UserInputService,ContextActionService,HapticEffect,HapticService,GamepadService,GuiService,Camera,StarterPlayer,StarterGui,RunService}.yaml`; [DUMP]; [WEB] DevForum "[Full Release] Input Action System (IAS) & Newly Converted Player Scripts!" (2026-06-11, topic 4678416), "[Full Release] Input Action Manager" (2026-10-29, topic 4965021), "[Studio Beta] No-code Hotkey Hints With InputActionLabel" (2026-08-06).

### 10.1 Recommendation

**Use the Input Action System (IAS) for all gameplay input** (throttle, brake, steer, handbrake, siren, lights, radar, camera look). Status: Studio Beta 2025-05 → Client Beta 2025-08 → **Full Release 2026-06-11**. It is instance-based (works from a Rojo project as plain instances), gives analog values with documented ranges on every device, binds touch buttons without custom code, and is **mandatory** for Server Authority. Keep `UserInputService` for device detection / UI-only needs and `ContextActionService` only as a fallback.

### 10.2 Input Action System

Hierarchy: `InputContext` → `InputAction` → `InputBinding` (one binding per device family). Contexts must be replicated to the client; for Server Authority they must be **descendants of the `Player`** (clone a template folder from `ReplicatedStorage` into each player on `PlayerAdded`, server-side).

| Class | Members |
|---|---|
| `InputContext` | `Enabled: boolean` (true), `Priority: number` (1000; higher wins), `Sink: boolean` (false; when true, consumes its bound KeyCodes so lower-priority contexts — including the default character controls — do not get them) |
| `InputAction` | `Type: Enum.InputActionType` (`Bool` default, `Direction1D`, `Direction2D`, `Direction3D`, `ViewportPosition`, `CFrame`), `Enabled`, `DisplayName`, `PreferredBinding: InputBinding? [RO]`; `:GetState(): any`; events `Pressed()`, `Released()` (Bool only), `StateChanged(value)`. (`InputAction:Fire` is [DEPR] → use `InputBinding:Fire(state)`.) |
| `InputBinding` | `KeyCode: Enum.KeyCode`; composite direction slots `Up`, `Down`, `Left`, `Right`, `Forward`, `Backward: Enum.KeyCode`; `PrimaryModifier`, `SecondaryModifier: Enum.KeyCode`; `UIButton: GuiButton?` (touch/on-screen button), `UIModifier`; `Scale: number` (1), `Vector2Scale`, `Vector3Scale`; `Deadzone: NumberRange` (0.1–1), `ResponseCurve: number` (1), `ClampMagnitudeToOne` (true); `PressedThreshold` (0.5), `ReleasedThreshold` (0.2) for analog→Bool; `PointerIndex`; `Type: Enum.InputBindingType` (`Automatic`, `Scriptable`); `:Fire(state)`, `:Recalibrate()` |
| `InputActionLabel` (GuiObject, **beta**) | shows the glyph/text of an action's preferred binding: `InputAction`, `ResolvedText [RO]`, `ResolvedImageContent [RO]`, `FontFace`, `TextSize`, `TextColor3`, `ImageColor3` |

Value ranges ([DOCS] `input/input-action-system.md#input-events`):

- `Bool`: `true/false`; analog sources (e.g. `ButtonR2`) cross `PressedThreshold`/`ReleasedThreshold`.
- `Direction1D`: number. Analog trigger via `KeyCode`/`Up` → `0..1`; via `Down` → `0..-1`. Keys/buttons → `1` or `0` (`-1` through `Down`).
- `Direction2D`: `Vector2` in `(-1,-1)..(1,1)`; `Thumbstick1`/`Thumbstick2` via `KeyCode`; keys via `Up/Down/Left/Right` (Up = +Y, Right = +X). Pixel-valued sources `Enum.KeyCode.MouseDelta` / `Enum.KeyCode.TouchDelta` need `Scale ≈ 0.01`.
- `ViewportPosition`: `Vector2` viewport pixels.

Driving layout that follows from this:

| Action | Type | Keyboard binding | Gamepad binding | Touch |
|---|---|---|---|---|
| `Throttle` | `Direction1D` | `Up = W`, `Down = S` (one binding gives −1..1) | `Up = ButtonR2`, `Down = ButtonL2` | two `UIButton` bindings (gas/brake) |
| `Steer` | `Direction1D` | `Up = D`, `Down = A` | `KeyCode = Thumbstick1` is 2D → use a `Direction2D` action and read `.X` | left/right `UIButton`s or a custom thumb-slider calling `InputBinding:Fire(x)` (`Type = Scriptable`) |
| `Handbrake`, `Siren`, `Lights`, `Horn` | `Bool` | `Space`, `Q`, `L`, `H` | `ButtonA`, `ButtonX`, `ButtonY`, `ButtonL3` | `UIButton`s |

- Read with `action:GetState()` inside the per-frame/fixed-step vehicle update (this is the Simulation-Access path); use `Pressed`/`StateChanged` for one-shot UI reactions.
- Enable the driving context (`Priority = 2000`, `Sink = true`) on seat entry and disable it on exit; this is the documented way to take the keys away from on-foot controls.
- `Workspace.PlayerScriptsUseInputActionSystem` (`Enum.RolloutState`, not script-writable): when `Enabled`, the default PlayerModule is the IAS-based version living under `StarterPlayer` (controlled by `StarterPlayer.CreateDefaultPlayerModule`), and the server can process player inputs.

### 10.3 Device detection

- **`UserInputService.PreferredInput`** `[RO]` → `Enum.PreferredInput`: `KeyboardAndMouse`, `Gamepad`, `Touch`, `MicroGamepad` (2025–26). This is the documented signal for choosing which HUD/prompts to show; listen with `UserInputService:GetPropertyChangedSignal("PreferredInput")`. `GetLastInputType()`/`LastInputTypeChanged` still exist, but the docs point to `PreferredInput` for mixed-input devices.
- Capability flags `[RO]`: `TouchEnabled`, `KeyboardEnabled`, `MouseEnabled`, `GamepadEnabled`, `GyroscopeEnabled`, `AccelerometerEnabled`, `VREnabled`. A touch laptop is `TouchEnabled` **and** `KeyboardEnabled` — never infer "mobile" from `TouchEnabled` alone.
- Screen class: `GuiService.ViewportDisplaySize` → `Enum.DisplaySize` (`Small` phones/tablets/handhelds, `Medium` laptops/monitors, `Large` TVs). `GuiService:IsTenFootInterface()` is superseded.
- Accessibility: `GuiService.ReducedMotionEnabled [RO]`, `GuiService.PreferredTransparency [RO]`.

### 10.4 `UserInputService` (still valid for UI/utility)

- Events: `InputBegan(input: InputObject, gameProcessedEvent: boolean)`, `InputChanged(...)`, `InputEnded(...)`; **always early-return when `gameProcessedEvent` is true** (typing in a TextBox, clicking UI). `TouchStarted/Moved/Ended(touch, gp)`, `TouchTap`, `TouchPan`, `TouchPinch`, `GamepadConnected(gamepad: Enum.UserInputType)`, `GamepadDisconnected`, `JumpRequest()`, `WindowFocusReleased()`.
- `InputObject`: `KeyCode`, `UserInputType`, `UserInputState` (`Begin`, `Change`, `End`, `Cancel`), `Position: Vector3`, `Delta: Vector3`. For mouse/touch `Position.X/Y` are screen pixels (GUI inset accounted for), wheel in `Position.Z`. Legacy gamepad convention — thumbsticks report `Position.X/Y` in −1..1 on `InputChanged` with `KeyCode = Thumbstick1/2`, triggers `ButtonL2/ButtonR2` report `Position.Z` in 0..1 — is long-standing behaviour but is not spelled out in the current reference text (UNVERIFIED there; IAS documents the ranges).
- Polling: `IsKeyDown(keyCode)`, `IsGamepadButtonDown(gamepad, keyCode)`, `GetGamepadState(gamepad): {InputObject}`, `GetConnectedGamepads()`, `GetMouseLocation(): Vector2`, `GetMouseDelta(): Vector2` (only meaningful when the mouse is locked), `GetKeysPressed()`.
- Mouse lock: `UserInputService.MouseBehavior` = `Enum.MouseBehavior.Default | LockCenter | LockCurrentPosition`; `MouseIconEnabled: boolean`. The default camera script also writes `MouseBehavior` each frame (shift-lock/first person) — with a custom camera, own it yourself. `Player.DevEnableMouseLock = false` / `StarterPlayer.EnableMouseLockOption = false` removes shift-lock.
- Glyphs: `GetImageForKeyCode(keyCode): string`, `GetStringForKeyCode(keyCode)`.
- Deprecated: `ModalEnabled` → `GuiService.TouchControlsEnabled`.

### 10.5 `ContextActionService` (fallback / quick binds)

`ContextActionService:BindAction(actionName: string, functionToBind: (actionName: string, inputState: Enum.UserInputState, inputObject: InputObject) -> Enum.ContextActionResult?, createTouchButton: boolean, ...: Enum.KeyCode | Enum.UserInputType)`; `:BindActionAtPriority(actionName, fn, createTouchButton, priorityLevel: number, ...)` (`Enum.ContextActionPriority.Low/Medium/High` `.Value`); `:UnbindAction(actionName)`; touch-button helpers `:SetTitle(actionName, title)`, `:SetImage(actionName, image)`, `:SetPosition(actionName, position: UDim2)` (position inside the ContextButtonFrame), `:SetDescription`, `:GetButton(actionName): ImageButton?` `[Yields]`. The handler should return `Enum.ContextActionResult.Sink` (default when nothing is returned) or `.Pass` to let lower-priority binds/default controls see the input. The handler fires for `Begin`, `Change` (analog) and `End`/`Cancel` — check `inputState`.

### 10.6 Touch

- Default on-screen controls live in `PlayerGui.TouchGui` (created by the PlayerModule). Hide them while driving: **`GuiService.TouchControlsEnabled = false`** (documented: "enable and disable touch controls and touch control display UI"), restore on exit. Alternative per-player property: `Player.DevTouchMovementMode = Enum.DevTouchMovementMode.Scriptable` (items: `UserChoice`, `Thumbstick`, `DPad`, `Thumbpad`, `ClickToMove`, `Scriptable`, `DynamicThumbstick`); defaults come from `StarterPlayer.DevTouchMovementMode` / `DevComputerMovementMode` (`UserChoice`, `KeyboardMouse`, `ClickToMove`, `Scriptable`).
- `require(PlayerScripts:WaitForChild("PlayerModule")):GetControls():Disable()` is the well-known community pattern for freezing character controls; it is **not in the official docs** (UNVERIFIED API of a Roblox-owned script that was rewritten for IAS in 2026). Prefer: sinking `InputContext` + `TouchControlsEnabled = false` + the fact that a seated humanoid cannot walk.
- `StarterGui.ScreenOrientation: Enum.ScreenOrientation` (`LandscapeLeft`, `LandscapeRight`, `LandscapeSensor`, `Portrait`, `Sensor`). The docs state the default is **`Sensor`** (follows the device, so portrait is possible) — set `LandscapeSensor` explicitly in the project file for a driving game.
- Custom touch buttons: `GuiButton` with `InputBinding.UIButton`; keep buttons ≥ ~44 px effective size and inside the safe area (§11).

### 10.7 Gamepad UI navigation and cursor

`GuiService.SelectedObject: GuiObject?` (set to focus a button for gamepad navigation; `nil` to release), `GuiService.GuiNavigationEnabled`, `GuiService.AutoSelectGuiEnabled`, `GuiObject.Selectable`, `GuiObject.NextSelectionUp/Down/Left/Right`, `GuiObject.SelectionGroup` (+ `SelectionBehaviorUp/…`), events `SelectionGained`/`SelectionLost`. `GamepadService:EnableGamepadCursor(guiObject: GuiObject?)` / `:DisableGamepadCursor()` gives a virtual cursor. Reserved: `ButtonStart` always opens the Roblox menu; `Esc`, `F9`, `F11`, `F12`, `PrintScreen` are reserved on desktop.

### 10.8 Haptics

- **`HapticEffect`** (instance; current API): `Type: Enum.HapticEffectType` (`UIClick` default, `UIHover`, `UINotification`, `GameplayExplosion`, `GameplayCollision`, `Custom`), `Looped`, `Position: Vector3`, `Radius` (3), `:Play()`, `:Stop()`, `:SetWaveformKeys({FloatCurveKey})`/`:GetWaveformKeys()` (for `Custom`), event `Ended()`. Create and `:Play()` it from a client script (where it must be parented is not stated in the reference text read — UNVERIFIED; the `Position`/`Radius` properties suggest a spatial falloff when placed in the world). Supported: iOS/Android phones with haptics, PlayStation and Xbox gamepads, Quest Touch.
- **`HapticService` is deprecated as a whole** ("superseded by `HapticEffect`"): `:SetMotor(gamepad: Enum.UserInputType, motor: Enum.VibrationMotor, value: number)`, `:IsVibrationSupported`, `:IsMotorSupported`, `:GetMotor`. `Enum.VibrationMotor` = `Large`, `Small`, `LeftTrigger`, `RightTrigger`, `LeftHand`, `RightHand`. Use only if continuous engine rumble with fine amplitude control proves impossible with a looped `Custom` `HapticEffect`.

### 10.9 Camera

- `workspace.CurrentCamera` (client; can be replaced — re-fetch on `workspace:GetPropertyChangedSignal("CurrentCamera")`). Properties: `CameraType: Enum.CameraType` (`Fixed`, `Attach`, `Watch`, `Track`, `Follow`, `Custom` = default scripts, `Scriptable` = "no default behavior", `Orbital`), `CFrame`, `Focus: CFrame` (tell the engine where to prioritise lighting/streaming detail — **set it yourself when scripting the camera**), `CameraSubject: Instance` (Humanoid or BasePart; cannot be nil; default scripts add a vertical offset for `VehicleSeat`), `FieldOfView` (vertical degrees, clamped 1–120, default 70), `FieldOfViewMode`, `DiagonalFieldOfView`, `MaxAxisFieldOfView`, `ViewportSize [RO]`, `NearPlaneZ [RO]`.
- Methods: `WorldToViewportPoint(worldPoint): (Vector3, boolean)` (x, y in pixels, z depth; second value = on screen), `WorldToScreenPoint` (accounts for GUI inset), `ViewportPointToRay(x, y, depth = 0): Ray`, `ScreenPointToRay`, `GetRenderCFrame()`. `Camera:Interpolate` is [DEPR].
- Custom chase camera pattern: on seat entry set `camera.CameraType = Enum.CameraType.Scriptable`; each frame in `RunService:BindToRenderStep("VehicleCamera", Enum.RenderPriority.Camera.Value, fn)` (or `PreRender`) set `camera.CFrame` and `camera.Focus`, scale smoothing by `dt`; on exit `UnbindFromRenderStep` and restore `CameraType = Custom` and `CameraSubject = humanoid`. The default camera module keeps running under `Custom`; under `Scriptable` it leaves `CFrame` alone.
- Zoom limits / modes when using default scripts: `Player.CameraMinZoomDistance`, `CameraMaxZoomDistance`, `CameraMode` (`Classic`, `LockFirstPerson`), `DevCameraOcclusionMode` (`Zoom`, `Invisicam`), `StarterPlayer.DevComputerCameraMovementMode`, `DevTouchCameraMovementMode`.
- Under Server Authority the server can read `Player:GetCameraState()` → `{CFrame, FieldOfView, ViewportSize}`.

---

## 11. UI

Sources: [DOCS] `ui/{on-screen-containers,in-experience-containers,list-flex-layouts,appearance-modifiers,size-modifiers,rich-text,viewport-frames,proximity-prompts,position-and-size}.md`, `reference/engine/classes/{ScreenGui,LayerCollector,GuiObject,UIStroke,UICorner,UIListLayout,UIFlexItem,ViewportFrame,TweenService,ProximityPrompt,BillboardGui,SurfaceGui,Highlight,EditableImage,EditableMesh,AssetService,StarterGui,GuiService}.yaml`, `reference/engine/datatypes/Font.yaml`, enums `ScreenInsets`, `SafeAreaCompatibility`; [DUMP]; [MANIFEST].

Defaults quoted as "(dump default)" are what `Instance.new()` produces; several differ from what Studio's Insert menu produces — when building UI purely from code/Rojo, **set every layout-relevant property explicitly**.

### 11.1 ScreenGui / containers

| Property | Values | Notes |
|---|---|---|
| `ScreenGui.ScreenInsets` | `Enum.ScreenInsets`: `None`, `DeviceSafeInsets`, `CoreUISafeInsets` (default), `TopbarSafeInsets` | `CoreUISafeInsets` = clear of notches **and** Roblox top-bar buttons → use for all interactive HUD. `DeviceSafeInsets` = clear of notches only (may sit under the top bar). `None` = full screen, only for backgrounds/vignettes. `TopbarSafeInsets` = the free strip inside the top bar (dynamic). |
| `ScreenGui.IgnoreGuiInset` | boolean (false) | legacy switch; `true` moves `ScreenInsets` from `CoreUISafeInsets` to `DeviceSafeInsets`. Prefer setting `ScreenInsets` directly. |
| `ScreenGui.SafeAreaCompatibility` | `Enum.SafeAreaCompatibility`: `None`, `FullscreenExtension` (default) | `FullscreenExtension` auto-extends the *background* of any descendant that covers the whole safe area out to the physical screen edges. |
| `ScreenGui.ClipToDeviceSafeArea` | boolean (true) | clips descendants to the device safe area |
| `ScreenGui.DisplayOrder` | int (0) | higher draws on top across ScreenGuis |
| `LayerCollector.ResetOnSpawn` | boolean (true) | when true the GUI is destroyed and re-cloned from `StarterGui` on every respawn (state + connections lost). Set **false** for HUD/menus; only direct children of `StarterGui` honour `false`. |
| `LayerCollector.ZIndexBehavior` | `Enum.ZIndexBehavior`: `Sibling` (documented default), `Global` | with `Sibling`, children always draw above parents; `ZIndex` orders siblings. Set explicitly. |
| `LayerCollector.Enabled` | boolean | show/hide whole GUI |

- GUIs must live under `Players.LocalPlayer.PlayerGui` to render (objects in `StarterGui` are templates copied on spawn). Client scripts reach them via `player:WaitForChild("PlayerGui"):WaitForChild("Hud")`.
- `GuiService:GetGuiInset(): (Vector2, Vector2)` (top-left, bottom-right insets, only relevant for `IgnoreGuiInset = false`), `GuiService.TopbarInset: Rect [RO]` (free area between Roblox's left controls and the safe-area edge; changes at runtime).
- `GuiObject` essentials: `Size`/`Position: UDim2` (`UDim2.fromScale(x, y)`, `UDim2.fromOffset(px, py)`, `UDim2.new(sx, ox, sy, oy)`), `AnchorPoint: Vector2`, `AutomaticSize: Enum.AutomaticSize` (`None`, `X`, `Y`, `XY`), `LayoutOrder`, `ZIndex`, `Visible`, `Active` (sinks input), `Interactable`, `ClipsDescendants`, `BackgroundTransparency`, `BorderSizePixel` (legacy border; set 0 and use `UIStroke`), `Rotation`, `AbsoluteSize/AbsolutePosition [RO]`, `GuiState [RO]`.
- Buttons: prefer `GuiButton.Activated(inputObject, clickCount)` (fires for mouse, touch and gamepad) over `MouseButton1Click`. `GuiButton.HoverHapticEffect` / `PressHapticEffect: HapticEffect` (2026).

### 11.2 Layout / style modifiers

- `UIScale.Scale` (multiplies the parent's whole subtree; the standard way to scale a pixel-designed HUD: `scale = min(viewport.X / 1920, viewport.Y / 1080)` updated on `Camera:GetPropertyChangedSignal("ViewportSize")`).
- `UIAspectRatioConstraint`: `AspectRatio` (w/h), `AspectType: Enum.AspectType` (`FitWithinMaxSize`, `ScaleWithParentSize`), `DominantAxis: Enum.DominantAxis` (`Width`, `Height`). `UISizeConstraint`: `MinSize`, `MaxSize: Vector2`. `UITextSizeConstraint`: `MinTextSize`, `MaxTextSize`. `UIPadding`: `PaddingTop/Bottom/Left/Right: UDim`.
- `UICorner.CornerRadius: UDim` (dump default `UDim.new(0, 8)`); **(2026)** per-corner `TopLeftRadius`, `TopRightRadius`, `BottomLeftRadius`, `BottomRightRadius`.
- `UIStroke`: `Thickness`, `Color`, `Transparency`, `ApplyStrokeMode: Enum.ApplyStrokeMode` (`Contextual` = text outline when parented to a text object, `Border` = the object's border), `LineJoinMode`, `Enabled`; **(2026)** `StrokeSizingMode`, `BorderStrokePosition`, `BorderOffset`, `ZIndex`.
- `UIGradient`: `Color: ColorSequence`, `Transparency: NumberSequence`, `Rotation`, `Offset`, `Enabled`; **(2026)** `Type: Enum.GradientType` (`Linear`, `Radial`, `Conical`, `Elliptical`), `TileMode`, `Scale`.
- `UIListLayout`: `FillDirection: Enum.FillDirection` (`Horizontal`, `Vertical`), `HorizontalAlignment`, `VerticalAlignment`, `SortOrder: Enum.SortOrder` (`LayoutOrder`, `Name`; set `LayoutOrder` explicitly), `Padding: UDim`, `Wraps: boolean`, **flex:** `HorizontalFlex` / `VerticalFlex: Enum.UIFlexAlignment` (`None`, `Fill`, `SpaceAround`, `SpaceBetween`, `SpaceEvenly`), `ItemLineAlignment: Enum.ItemLineAlignment` (`Automatic`, `Start`, `Center`, `End`, `Stretch`), `AbsoluteContentSize [RO]`. Per-child **`UIFlexItem`**: `FlexMode: Enum.UIFlexMode` (`None`, `Grow`, `Shrink`, `Fill`, `Custom`), `GrowRatio`, `ShrinkRatio`, `ItemLineAlignment`.
- Also `UIGridLayout`, `UITableLayout`, `UIPageLayout`.
- `CanvasGroup`: `GroupTransparency`, `GroupColor3` — fades a whole subtree as one layer (renders to a texture: costs memory, resolution may be reduced on low-end; do not nest deeply).
- `ScrollingFrame`: `CanvasSize: UDim2`, `AutomaticCanvasSize: Enum.AutomaticSize`, `ScrollingDirection`, `ScrollBarThickness`, `CanvasPosition`. Dump default `CanvasSize = {0,0},{2,0}` — set it or use `AutomaticCanvasSize = Y`.
- `ImageLabel`/`ImageButton`: `Image: ContentId`, `ImageColor3`, `ImageTransparency`, `ScaleType: Enum.ScaleType` (`Stretch`, `Slice`, `Tile`, `Fit`, `Crop`), `SliceCenter: Rect`, `SliceScale`, `ImageRectOffset/Size`, `ResampleMode: Enum.ResamplerMode` (`Default`, `Pixelated`), `IsLoaded [RO]`.

### 11.3 Text and fonts

- Text objects (`TextLabel`, `TextButton`, `TextBox`): `Text`, `TextColor3`, `TextSize` (dump default **8** — always set), `TextScaled`, `TextWrapped`, `TextXAlignment`/`TextYAlignment`, `TextTruncate`, `RichText`, `LineHeight`, `TextTransparency`, `TextStrokeTransparency`/`TextStrokeColor3`, `MaxVisibleGraphemes` (typewriter effect), `TextBounds [RO]`, `ContentText [RO]`, **`FontFace: Font`** (the `Font: Enum.Font` property is the legacy/hidden form).
- `Font` constructors: `Font.new(family: string, weight: Enum.FontWeight = Regular, style: Enum.FontStyle = Normal)`, `Font.fromEnum(Enum.Font.X)`, `Font.fromName(name: string, weight?, style?)` (e.g. `Font.fromName("Michroma")`), `Font.fromId(assetId: number, weight?, style?)`. Fields `Family`, `Weight`, `Style`, `Bold`. `Enum.FontWeight`: `Thin`, `ExtraLight`, `Light`, `Regular`, `Medium`, `SemiBold`, `Bold`, `ExtraBold`, `Heavy`. `Enum.FontStyle`: `Normal`, `Italic`. A weight a family does not ship falls back to the nearest available.
- **Built-in families** ([MANIFEST] `content/fonts/families/*.json` → `rbxasset://fonts/families/<Name>.json`): `AccanthisADFStd`, `AmaticSC`, `Arimo`, `Balthazar`, `Bangers`, `BuilderExtended`, `BuilderMono`, `BuilderSans`, `ComicNeueAngular`, `Creepster`, `DenkOne`, `Fondamento`, `FredokaOne`, `GrenzeGotisch`, `Guru`, `HighwayGothic`, `Inconsolata`, `IndieFlower`, `JosefinSans`, `Jura`, `Kalam`, `LegacyArial`, `LegacyArimo`, `LuckiestGuy`, `Merriweather`, `Michroma`, `Montserrat`, `NotoSansCJKFallback`, `Nunito`, `Oswald`, `PatrickHand`, `PermanentMarker`, `PressStart2P`, `Roboto`, `RobotoCondensed`, `RobotoMono`, `RomanAntique`, `Sarpanch`, `SourceSansPro`, `SpecialElite`, `TitilliumWeb`, `Ubuntu`, `Zekton`. Good fits for a police HUD: `HighwayGothic` (road-sign look), `Michroma`/`Sarpanch`/`Zekton` (dashboard), `RobotoMono`/`BuilderMono` (plates, radar digits), `BuilderSans` (Roblox's current UI face; has Regular/Medium/Bold/ExtraBold), `Montserrat` (Regular/Medium/Bold/Black). Note: there is **no `Gotham` family file** although `Enum.Font.Gotham*` items remain — `Font.fromEnum(Enum.Font.Gotham)` resolves to a substitute; do not design around Gotham.
- `Enum.Font` items (for `Font.fromEnum`): `SourceSans`, `SourceSansBold`, `SourceSansLight`, `SourceSansItalic`, `SourceSansSemibold`, `Arial`, `ArialBold`, `Highway`, `SciFi`, `Arcade`, `Code`, `Cartoon`, `Fantasy`, `Antique`, `Bodoni`, `Garamond`, `Gotham`, `GothamMedium`, `GothamBold`, `GothamBlack`, `AmaticSC`, `Bangers`, `Creepster`, `DenkOne`, `Fondamento`, `FredokaOne`, `GrenzeGotisch`, `IndieFlower`, `JosefinSans`, `Jura`, `Kalam`, `LuckiestGuy`, `Merriweather`, `Michroma`, `Nunito`, `Oswald`, `PatrickHand`, `PermanentMarker`, `Roboto`, `RobotoCondensed`, `RobotoMono`, `Sarpanch`, `SpecialElite`, `TitilliumWeb`, `Ubuntu`, `BuilderSans`, `BuilderSansMedium`, `BuilderSansBold`, `BuilderSansExtraBold`, `Arimo`, `ArimoBold`, `Legacy`, `Unknown`.
- **RichText** (`RichText = true`): `<b>`, `<i>`, `<u>`, `<s>`, `<br/>`, `<uppercase>` / `<uc>`, `<smallcaps>` / `<sc>`, `<mark color="#RRGGBB" transparency="0.5">`, `<stroke color="#00A2FF" thickness="2" transparency="0.25" joins="miter">`, `<font color="#FF7800">` or `color="rgb(255,125,0)"`, `<font size="40">`, `<font face="Michroma">`, `<font family="rbxasset://fonts/families/Michroma.json">`, `<font weight="heavy">` / `weight="900"`, `<font transparency="0.5">`, comments `<!-- -->`. Escape `<`, `>`, `"`, `'`, `&` as `&lt;`, `&gt;`, `&quot;`, `&apos;`, `&amp;` — **always escape player-derived strings** inserted into rich text (names, plates), otherwise tags break or inject styling. Malformed markup renders the raw string.

### 11.4 TweenService

```lua
local info = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0)
--                          time, easingStyle,          easingDirection,          repeatCount (-1 = forever), reverses, delayTime
local tween = TweenService:Create(frame, info, { Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0 })
tween:Play()            -- :Pause(), :Cancel(); tween.Completed:Connect(function(state: Enum.PlaybackState) end)
```

`TweenInfo.new` defaults: `(1, Quad, Out, 0, false, 0)`. `Enum.EasingStyle`: `Linear`, `Sine`, `Back`, `Quad`, `Quart`, `Quint`, `Bounce`, `Elastic`, `Exponential`, `Circular`, `Cubic`, and (2026) `Bezier`, `Spring`. `TweenService:GetValue(alpha, style, direction): number` (pure easing function), **(2026)** `TweenService:SmoothDamp(current, target, velocity, smoothTime, maxSpeed, dt): (value, velocity)` (critically-damped follower; works on numbers/vectors per the docs sample — handy for camera/needle smoothing). Tweens interpolate properties only (not attributes); tweening a destroyed instance is harmless; a server-side tween replicates every property step (do UI/cosmetic tweens on the client).

### 11.5 ViewportFrame (garage preview)

- `ViewportFrame`: `CurrentCamera: Camera` (create a `Camera`, parent it **inside** the ViewportFrame, assign), `Ambient`, `LightColor`, `LightDirection`, `ImageColor3`, `ImageTransparency`. Put the model directly under the frame, or under a child **`WorldModel`** when it needs physics queries/animation (`Humanoid`/`Animator`, raycasts, `Motor6D` updates).
- Lighting is only `Ambient` + one directional light (`LightColor`, `LightDirection`); a child `Sky` can supply a cubemap for reflections (only its six `Skybox…` faces are used). Long-standing limitations — no shadows, no post-processing, no particles/beams/trails, no terrain, no dynamic lights — are not enumerated in the current guide (UNVERIFIED there, but assume them). The viewport is re-rendered when its contents change (a spinning car re-renders every frame — fine for one preview, expensive for a grid of live previews; for inventory grids show static thumbnails or pause rotation off-screen).
- Fit a model: `local cf, size = model:GetBoundingBox()`; camera distance `d = (size.Magnitude / 2) / math.tan(math.rad(camera.FieldOfView / 2))`; `camera.CFrame = CFrame.lookAt(cf.Position + dir * d, cf.Position)`.
- Clone with `model:Clone()` (ensure `Archivable = true`) and strip scripts/sounds/constraints from the preview clone; anchor everything.

### 11.6 Core GUI control

- `StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.X, boolean)`; `Enum.CoreGuiType`: `PlayerList`, `Health`, `Backpack`, `Chat`, `All`, `EmotesMenu`, `SelfView`, `Captures`, `AvatarSwitcher`, `ExperienceShop`. Client only.
- `StarterGui:SetCore(name: string, value)` options (documented list): `"ResetButtonCallback"` (`false` disables the Reset button; or a `BindableEvent` fired instead of resetting), `"SendNotification"` (`{Title, Text, Icon?, Duration?, Callback?: BindableFunction, Button1?, Button2?}`), `"TopbarEnabled"` (boolean), `"ChatActive"`, `"ChatMakeSystemMessage"` (legacy chat only), `"BadgesNotificationsActive"`, `"PointsNotificationsActive"`, `"DevConsoleVisible"`, `"PromptSendFriendRequest"`, `"PromptUnfriend"`, `"PromptBlockPlayer"`, `"PromptUnblockPlayer"`, `"AvatarContextMenuEnabled"`, `"AvatarContextMenuTarget"`, `"AddAvatarContextMenuOption"`, `"RemoveAvatarContextMenuOption"`, `"AvatarContextMenuTheme"`, `"CoreGuiChatConnections"`. `StarterGui:GetCore(name)` `[Yields]`.
- **`SetCore` throws if the core script has not registered the option yet** (the docs: it may be necessary to make multiple calls using `pcall` in case the respective core script has not yet loaded) — wrap in a retry loop:

```lua
local function setCoreRetry(name: string, value: any)
	for _ = 1, 20 do
		if pcall(StarterGui.SetCore, StarterGui, name, value) then return true end
		task.wait(0.25)
	end
	return false
end
setCoreRetry("ResetButtonCallback", false)
```

### 11.7 ProximityPrompt

- Properties: `ActionText` ("Interact"), `ObjectText`, `KeyboardKeyCode` (`E`), `GamepadKeyCode` (`ButtonX`), `HoldDuration` (0 = tap), `MaxActivationDistance` (10 studs, measured from the **character**), `RequiresLineOfSight` (**true** by default — the camera→prompt path must be clear, parent part/model excluded; set false for prompts inside car bodies), `Exclusivity: Enum.ProximityPromptExclusivity` (`OnePerButton`, `OneGlobally`, `AlwaysShow`), `ClickablePrompt` (true → tappable on touch/mouse), `Style` (`Default`/`Custom`), `UIOffset`, `Enabled`, `MaxIndicatorDistance`, `AutoLocalize`.
- Events (fire on **server and client**): `Triggered(playerWhoTriggered: Player)`, `TriggerEnded(player)`, `PromptButtonHoldBegan(player)`, `PromptButtonHoldEnded(player)`; client-only: `PromptShown(inputType: Enum.ProximityPromptInputType)`, `PromptHidden()`. Global versions on `ProximityPromptService` (`PromptTriggered(prompt, player)`, `PromptShown(prompt, inputType)`, … and `Enabled`, `MaxPromptsVisible`).
- Parent to a `BasePart`, `Attachment` or `Model` (with a primary part). Built-in UI handles keyboard/gamepad/touch. Server must re-validate distance/state on `Triggered` (clients can fire it). To customise visuals set `Style = Custom` and build UI from `ProximityPromptService.PromptShown/PromptHidden`.

### 11.8 World-space GUIs (dashboards, plates, light bars)

- **`SurfaceGui`**: `Adornee: Instance?` (or parent the gui to the part), **`Face: Enum.NormalId`** (`Right`, `Top`, `Back`, `Left`, `Bottom`, `Front` — set explicitly; `Front` is the −Z face, the direction `CFrame.LookVector` points), `SizingMode: Enum.SurfaceGuiSizingMode` (`PixelsPerStud` is the documented/Studio default, but the **dump default for `Instance.new` is `FixedSize`** with `CanvasSize = 800×600` → set `SizingMode` yourself), `PixelsPerStud` (50), `CanvasSize: Vector2`, `LightInfluence` (0–1; 0 = self-lit — what a dashboard wants), `Brightness` (0–1000, applies when `LightInfluence = 0`), `AlwaysOnTop`, `MaxDistance` (0 = no limit; docs recommend ~1000; set small, e.g. 60–150, for dashboards/plates to stop rendering far cars), `ZOffset`, `Active`, `ClipsDescendants`.
  - For interactive SurfaceGuis (buttons) parent the gui to `PlayerGui`/`StarterGui` with `Adornee` set; a SurfaceGui parented to a part in `Workspace` displays but its buttons do not receive input for LocalScripts unless under `PlayerGui`.
  - Each SurfaceGui is its own render target/draw cost; text re-rasterises when changed. For per-frame speedometers prefer rotating a needle `ImageLabel`/`Frame` over changing text every frame, and update numbers at ≤ 10 Hz.
- **`BillboardGui`**: `Adornee`, `Size: UDim2` (scale = studs, offset = pixels), `StudsOffset`, `StudsOffsetWorldSpace`, `ExtentsOffset`, `AlwaysOnTop`, `MaxDistance` (dump default inf), `LightInfluence`, `Brightness`, `DistanceStep`, `ClipsDescendants`, `PlayerToHideFrom`, `CurrentDistance [RO]`. Use `Size` in scale (studs) for world-fixed size, offset (px) for constant screen size (markers).
- **`Highlight`**: `Adornee`, `FillColor`, `FillTransparency` (0.5), `OutlineColor`, `OutlineTransparency`, `DepthMode: Enum.HighlightDepthMode` (`AlwaysOnTop`, `Occluded`), `Enabled`. **Limit: 255 simultaneous Highlights per client; extras are silently ignored**, and a Highlight with `Enabled = false` "still takes one of the 255 available slots" — destroy rather than disable. Costly on mobile — reserve for the active pursuit target and interactables, reuse a small pool by re-pointing `Adornee`.
- `Beam` (between two `Attachment`s: `Width0/1`, `Color`, `Transparency`, `Texture`, `TextureSpeed`, `TextureLength`, `TextureMode`, `LightEmission`, `LightInfluence`, `FaceCamera`, `Segments`, `CurveSize0/1`, `Brightness`, `ZOffset`) — GPS route line, tyre marks, light cones. `Trail` (two attachments on one moving part: `Lifetime`, `MinLength`, `MaxLength`, `WidthScale`, `Color`, `Transparency`, `Texture`; `:Clear()`) — skid marks/brake-light streaks. `ParticleEmitter` (`Rate`, `Lifetime`, `Speed`, `SpreadAngle`, `Size`, `Transparency`, `Color`, `Texture`, `Acceleration`, `Drag`, `LightEmission`, `LockedToPart`, `Enabled`; `:Emit(count)`, `:Clear()`; default texture `rbxasset://textures/particles/sparkles_main.dds`; built-ins include `rbxasset://textures/particles/smoke_main.dds`, `fire_main.dds`, `explosion01_smoke_main.dds`) — tyre smoke, exhaust, sparks; parent to a part or attachment.
- Lights: `PointLight` (`Range`), `SpotLight` and `SurfaceLight` (`Range`, `Angle`, `Face: Enum.NormalId`), all with `Brightness`, `Color`, `Enabled`, `Shadows`. Parent to a part or attachment (attachment parenting gives a precise origin; SpotLight on an attachment points along the attachment's facing per `Face`). Dynamic `Shadows = true` lights are expensive — headlights with shadows only on the local player's car; flashing light bars: toggle `Enabled`/`Brightness` on the client, never replicate each flash.

### 11.9 EditableImage / EditableMesh (procedural textures and meshes without uploads)

- Status: released APIs; `AssetService:CreateEditableImage({Size = Vector2.new(w, h)}?)` → `EditableImage?` (default 512×512; returns **nil** when the device's editable memory budget is exhausted), `AssetService:CreateEditableMesh(options?)` → `EditableMesh?` (empty), `CreateEditableImageAsync(content, options?)` / `CreateEditableMeshAsync(content, options?)` `[Yields]` (from existing assets — only assets owned by / shared with the experience owner, the group, or the local player).
- Use: `imageLabel.ImageContent = Content.fromObject(editableImage)`, `meshPart.TextureContent = Content.fromObject(editableImage)`; a visible mesh from an EditableMesh: `local part = AssetService:CreateMeshPartAsync(Content.fromObject(editableMesh), { CollisionFidelity = …, RenderFidelity = … })` (then `meshPart:ApplyMesh(part)` to swap an existing MeshPart's geometry).
- `EditableImage`: `Size [RO]`, `:WritePixelsBuffer(position: Vector2, size: Vector2, buffer)` (RGBA8), `:ReadPixelsBuffer(position, size): buffer`, `:DrawRectangle`, `:DrawCircle`, `:DrawLine`, `:DrawImage`, `:DrawImageTransformed`, `:Destroy()`. Only **one** EditableImage is updated on the display side per frame.
- `EditableMesh`: `:AddVertex(pos): id`, `:AddTriangle(v0, v1, v2): faceId`, `:AddNormal`, `:AddUV`, `:AddColor`, `:SetPosition(vertexId, pos)`, `:SetFaceNormals/UVs/Colors`, `:RemoveFace`, `:GetVertices()`, `:RaycastLocal(origin, direction)`, `FixedSize [RO]`, `:Destroy()`.
- **Permissions/limits:** "using EditableImage/EditableMesh **fails by default in published games**" → enable **Creator Dashboard ⟩ Configure ⟩ Settings ⟩ "Enable Mesh / Image APIs"** (Studio: Experience Settings ⟩ Security ⟩ "Allow Mesh / Image APIs"). Strict **client memory budgets** (server/Studio unlimited) — creation can return nil; always nil-check and keep a fallback. Editable content created at runtime is not persistent; treat it as local to the peer that built it (each client builds its own). `AssetService:CreateDataModelContentAsync(content, options?)` creates "ephemeral, DataModel-scoped content" under a server storage budget — replication semantics UNVERIFIED. To make it permanent, publish it as an asset with `AssetService:CreatePlatformContentAsync(object, Enum.AssetType.X, options?)` (Studio/plugin/Open Cloud Luau execution contexts — §16).
- Practical uses for us: generated licence-plate textures, minimap tiles, decal atlases; procedural low-poly car bodies are possible but must fit the mobile editable-memory budget — prefer building them offline and publishing as real mesh assets.

---

## 12. World building from code

Sources: [DOCS] `environment/lighting.md`, `effects/light-sources.md`, `parts/{index,materials,solid-modeling}.md`, `reference/engine/classes/{Lighting,Terrain,GeometryService,AssetService,Model,PVInstance,MeshPart,SpecialMesh,Part}.yaml`, enums `PartType`, `Material`, `Technology`, `LightingStyle`; [DUMP]; [MANIFEST]; [WEB] DevForum "Let There Be (Unified) Light! Unified Lighting is Fully Live" (2025-01-21, topic 3401512).

### 12.1 Lighting — `Technology` is gone, use `LightingStyle`

- **(2025) Unified Lighting is fully live.** `Lighting.Technology` is **[DEPR]**, and its read/write security is `RobloxScriptSecurity` (scripts cannot touch it). `Enum.Technology` still lists `Voxel`, `Compatibility`, `ShadowMap`, `Future` (`Legacy`, `Unified` deprecated items). The replacement is two properties:
  - `Lighting.LightingStyle: Enum.LightingStyle` = `Realistic` ("the most advanced and realistic lighting and shadows Roblox can deliver") or `Soft` ("a flat, retro-Roblox look"). Docs: "modifiable only in the Properties window" → set it in the project file (dump default `Realistic`).
  - `Lighting.PrioritizeLightingQuality: boolean` (true = keep advanced shadows/shaders and drop view distance first as the client's quality level falls; false = keep view distance).
  - So the answer to "is Future the default?" is: there is no per-place technology choice any more; `Realistic` is the Future-class pipeline that scales down automatically per device. Roblox's own Rojo example still writes `"Technology": "Future"` — harmless legacy; write `LightingStyle` instead.
- Core properties: `ClockTime` (0–24 hours; also `TimeOfDay: string` "HH:MM:SS"; `:SetMinutesAfterMidnight(n)`), `GeographicLatitude` (default 41.73), `Brightness` (sun/moon direct light), `Ambient` (shadowed-area colour), `OutdoorAmbient` (sky-lit colour), `ColorShift_Top`/`ColorShift_Bottom`, `EnvironmentDiffuseScale` and `EnvironmentSpecularScale` (0–1; ambient/reflections derived from the sky — raise these and lower `Ambient`/`OutdoorAmbient` for PBR looks), `ExposureCompensation`, `ShadowSoftness` (0–1; "only valid when `LightingStyle` is `Realistic`"), `GlobalShadows` (**dump default false; set `true`**), `FogStart/FogEnd/FogColor` (ignored when an `Atmosphere` exists), `LightAttenuationMode`, `AmbientOcclusionIntensity` (2026). Helpers: `:GetSunDirection()`, `:GetMoonDirection()`. A day/night cycle = tween/advance `ClockTime` on the server (replicates) or on each client (smoother).
- Children of `Lighting`: `Atmosphere` (`Density` 0–1, `Offset`, `Color`, `Decay`, `Glare`, `Haze`), `Sky` (six `Skybox*` faces; defaults are built-in `rbxasset://textures/sky/sky512_*.tex`; `SunTextureId`, `MoonTextureId`, `StarCount`, `CelestialBodiesShown`, `SunAngularSize`), post effects `BloomEffect` (`Intensity`, `Size`, `Threshold`), `ColorCorrectionEffect` (`Brightness`, `Contrast`, `Saturation`, `TintColor`), `SunRaysEffect` (`Intensity`, `Spread`), `DepthOfFieldEffect` (`FocusDistance`, `InFocusRadius`, `NearIntensity`, `FarIntensity`), `BlurEffect` (`Size`); all have `Enabled`. Post effects can also be parented to `workspace.CurrentCamera` for per-client effects (speed blur, damage tint). `Clouds` (`Cover`, `Density`, `Color`, `Enabled`) is parented to **`Workspace.Terrain`**, not Lighting.
- `Workspace.GlobalWind: Vector3` (studs/s) drives grass/clouds/particle wind; `AirDensity` matters only for aerodynamics (`Workspace.FluidForces`, per-part `EnableFluidForces`).

### 12.2 Parts and shapes

- `Part.Shape: Enum.PartType` = `Ball`, `Block`, `Cylinder`, `Wedge`, `CornerWedge`, **(2026) `Capsule`**. **Cylinder axis is the part's X axis** (documented: "a cylinder shape oriented along the X axis"): `Size.X` = length, `Size.Y`/`Size.Z` = diameter. A wheel standing on the ground rolling along world Z therefore has its part X axis pointing sideways (along the axle) — and a `HingeConstraint`/`CylindricalConstraint` attachment X axis along that same part X.
- Separate classes still exist: `WedgePart`, `CornerWedgePart`, `TrussPart` (`Style`), `SpawnLocation`, `Seat`, `VehicleSeat`. `Instance.new("Part")` is an unanchored `Block` (long-standing default size 4×1×2 — *(convention)*, not present in the dump); always set `Size`, `Anchored`, `CFrame` explicitly. WedgePart orientation convention (long-standing engine behaviour, not spelled out in current docs → verify with one probe): the slope rises toward the part's **+Z (Back)** face; the tall vertical face is Back, the thin edge is Front (−Z); `Terrain:FillWedge` "orientation is the same as an equivalent WedgePart".
- Materials (`Enum.Material`, all valid on parts unless noted): `Plastic`, `SmoothPlastic`, `Neon`, `Wood`, `WoodPlanks`, `Marble`, `Basalt`, `Slate`, `CrackedLava`, `Concrete`, `Limestone`, `Granite`, `Pavement`, `Brick`, `Pebble`, `Cobblestone`, `Rock`, `Sandstone`, `CorrodedMetal`, `DiamondPlate`, `Foil`, `Metal`, `Grass`, `LeafyGrass`, `Sand`, `Fabric`, `Snow`, `Mud`, `Ground`, `Asphalt`, `Salt`, `Ice`, `Glacier`, `Glass`, `ForceField`, `Cardboard`, `Carpet`, `CeramicTiles`, `ClayRoofTiles`, `RoofShingles`, `Leather`, `Plaster`, `Rubber`; terrain-only: `Air`, `Water`. Terrain accepts the natural/ground subset (`Asphalt`, `Basalt`, `Brick`, `Cobblestone`, `Concrete`, `CrackedLava`, `Glacier`, `Grass`, `Ground`, `Ice`, `LeafyGrass`, `Limestone`, `Mud`, `Pavement`, `Rock`, `Salt`, `Sand`, `Sandstone`, `Slate`, `Snow`, `WoodPlanks`, `Water`, `Air`) — exact terrain list is UNVERIFIED in the pages read; unsupported materials throw in `Fill*`.
- Each material has default physical properties (friction etc.); set `CustomPhysicalProperties` on tyres and road rather than relying on material defaults. `MaterialVariant` (in `MaterialService`; `BaseMaterial`, `ColorMap`, `NormalMap`, `RoughnessMap`, `MetalnessMap`, `StudsPerTile`, `MaterialPattern`, `CustomPhysicalProperties`) + `BasePart.MaterialVariant = "Name"` gives custom tiling road/lane materials — the maps need image assets. `MaterialService:SetBaseMaterialOverride(material, variantName)` swaps a base material globally.
- `Decal` (`Texture: ContentId`, `Face: Enum.NormalId`, `Color3`, `Transparency`, `ZIndex`; 2026 adds PBR/UV fields `ColorMapContent`, `NormalMapContent`, `UVOffset`, `UVScale`, `Rotation`, `EmissiveStrength`) and `Texture` (adds `StudsPerTileU/V`, `OffsetStudsU/V`) need image assets. `SurfaceAppearance` maps are read-only to scripts.
- Colour: `BasePart.Color: Color3` (`Color3.fromRGB(r, g, b)` 0–255, `Color3.new(r, g, b)` 0–1, `Color3.fromHex("#RRGGBB")`). `Transparency` 0–1, `Reflectance`, `CastShadow`.

### 12.3 Meshes and what can be created without Studio

| Route | Works from scripts? | Notes |
|---|---|---|
| `MeshPart.MeshId` / `MeshContent` | **read-only** (write security `NotAccessibleSecurity`) | cannot be assigned at runtime |
| `AssetService:CreateMeshPartAsync(meshContent: Content, options: {CollisionFidelity?, RenderFidelity?, FluidFidelity?}?): MeshPart` `[Yields]` | yes (server or client) | creates a MeshPart from an existing mesh asset id (`Content.fromAssetId(id)` / `Content.fromUri("rbxassetid://id")`) or from an `EditableMesh` (`Content.fromObject(em)`); throws on failure; `meshPart:ApplyMesh(other)` swaps geometry |
| `SpecialMesh` (child of a `Part`) | **`MeshId` and `TextureId` are scriptable** (plain `ContentId` properties) | `MeshType: Enum.MeshType` = `Head`, `Torso`, `Wedge`, `Sphere`, `Cylinder`, `FileMesh`, `Brick` (+ deprecated items); `Scale: Vector3`, `Offset: Vector3`, `VertexColor`. Visual only — **collision stays the parent part's box**; no PBR/`SurfaceAppearance`. Good for cheap cosmetic meshes on a simple collider. |
| `GeometryService` (in-experience solid modelling) | yes, `[Yields]` | `UnionAsync(part, parts, options?)`, `SubtractAsync(part, parts, options?)`, `IntersectAsync(part, parts, options?)` → `{PartOperation | MeshPart}` (unparented; options `CollisionFidelity`, `RenderFidelity`, `FluidFidelity`, `SplitApart`); **(2026)** `SweepPartAsync(part, cframes, options?) → MeshPart` (extrude a profile along a path — roads, curbs, guard rails), `CreateBasicMeshPart(shape, options)`, `BakeToMeshAsync`, `FragmentAsync`. Limits: results above 20,000 triangles are simplified/error; client-side use only with client-created parts and no replication. Legacy `BasePart:UnionAsync/SubtractAsync/IntersectAsync(parts, collisionFidelity?, renderFidelity?)` still exist. CSG is slow (tens of ms to seconds) — do it at server start/loading, never per frame; `PartOperation`s are not updated by the Open Cloud place-publish API. |
| `EditableMesh` / `EditableImage` | yes, with the experience toggle (§11.9) | memory-budgeted on clients |
| Built-in `rbxasset://` meshes | — | [MANIFEST] has **no general-purpose mesh library**: only avatar body meshes (`rbxasset://avatar/meshes/torso.mesh`, `leftarm.mesh`, …, `rbxasset://avatar/heads/head.mesh` + `headA`…`headP`), `rbxasset://models/MaterialManager/sphere.mesh` / `smooth_sphere.mesh`, and importer preview meshes. Nothing vehicle- or prop-like. |
| Built-in textures | — | `rbxasset://textures/particles/*` (`smoke_main.dds`, `fire_main.dds`, `sparkles_main.dds`, `explosion01_*`, `forcefield_*`, `SquareParticle.png`), top-level `rbxasset://textures/` files such as `glow.png`, `gradient.png`, `whiteCircle.png`, `smallWhiteCircle.png`, `triangle.png`, `sparkle.png`, `face.png`, `Blank.png`, `noise.dds`, `grid2.png`/`grid4.png`/`grid16.png`, `blackBkg_round.png`/`blackBkg_square.png`, plus ~1,400 files under `rbxasset://textures/ui/` (Roblox core-UI art; subject to change between client versions — do not depend on specific ones without a fallback). Sky: `rbxasset://sky/sun.jpg`, `moon.jpg`. |

Consequence: a fully code-built world is **Parts (+ `SpecialMesh` primitives) + CSG/sweeps + Terrain + procedural EditableMesh**, with real mesh/texture/audio assets arriving only through Open Cloud uploads (§16.4).

### 12.4 Terrain

- `workspace.Terrain` (singleton; a `BasePart`). Voxels are **4 studs**; world limit ±128,000 studs per axis.
- `Terrain:FillBlock(cframe: CFrame, size: Vector3, material: Enum.Material)`, `:FillWedge(cframe, size, material)`, `:FillBall(center: Vector3, radius: number, material)`, `:FillCylinder(cframe, height, radius, material)`, `:FillRegion(region: Region3, resolution: 4, material)`, `:ReplaceMaterial(region, 4, from, to)`, `:Clear()`. Fill with `Enum.Material.Air` to carve.
- `Terrain:WriteVoxels(region: Region3, resolution: 4, materials: {{{Enum.Material}}}, occupancy: {{{number}}})` / `:ReadVoxels(region, 4)` — region must be aligned to the 4-stud grid (`Region3:ExpandToGrid(4)`), 3D arrays indexed `[x][y][z]` matching the region size exactly, ≤ 4,194,304 voxels per call. Newer channel APIs: `ReadVoxelChannels`/`WriteVoxelChannels(region, 4, channels)`.
- `Terrain.WaterColor/WaterTransparency/WaterWaveSize/WaterWaveSpeed/WaterReflectance`, `Decoration` (animated grass), `GrassLength`, `:SetMaterialColor(material, color)`.
- Terrain is smooth (marching-cubes-like): thin features under ~4 studs vanish and flat roads come out slightly bumpy — **build roads from Parts** (flat, exact collision, cheap) and use terrain for grass/hills/water. Generating large terrain at runtime costs server start time and replicates as voxel data; it cannot be authored by Rojo JSON (binary) — generate in a server bootstrap script or ship a `.rbxm`.

### 12.5 Models, pivots, welding

- `PVInstance:GetPivot(): CFrame`, `:PivotTo(cf: CFrame)` (moves a whole `Model` or a part with all descendants; the replacement for deprecated `SetPrimaryPartCFrame`). `Model.PrimaryPart` (pivot = primary part's `CFrame * PivotOffset`, else bounding-box centre via `WorldPivot`), `BasePart.PivotOffset`.
- `Model:GetBoundingBox(): (CFrame, Vector3)`, `:GetExtentsSize(): Vector3`, `:ScaleTo(factor: number)` / `:GetScale()` (uniform scale of parts, joints, constraints lengths), `:MoveTo(position)` (moves up to avoid collisions — rarely what you want), `:TranslateBy(delta)`.
- Moving physics assemblies: `PivotTo` on an unanchored, client-owned car from the server is a teleport the owner may overwrite; pause ownership (`SetNetworkOwner(nil)`), zero velocities, pivot, then re-assign. `workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)` moves many anchored parts cheaply.
- Joining parts rigidly: **`WeldConstraint`** (`Part0`, `Part1`; preserves current relative placement; parts can be moved later with `PivotTo` on the model) is the default choice. `Weld` (`C0`, `C1` explicit offsets: `Part1.CFrame = Part0.CFrame * C0 * C1:Inverse()`), `Motor6D` (animatable joint; drive `Transform`/animations — for spinning visual wheels or steering-wheel visuals), `RigidConstraint` (attachment based). An assembly with any anchored part is entirely static. Welds between an anchored and an unanchored part pin the unanchored one.
- `Instance.new(className)` then set properties, **parent last**; `Instance.fromExisting(inst)` (shallow clone without children), `:Clone()` (deep; returns nil if `Archivable = false`), `:Destroy()` (locks parent, disconnects all connections on the instance and descendants), `Debris:AddItem(inst, lifetime)`.
- `PathfindingService` (`:CreatePath(agentParams)`, `Path:ComputeAsync(a, b)`, `Path:GetWaypoints()`) builds a walk nav-mesh for humanoid-shaped agents; it has no notion of lanes, direction of travel, turn radius or vehicle width — **not suitable for road traffic**. Use our own road graph (nodes/lanes as data) for AI vehicles; keep PathfindingService for pedestrians if any. (Dec 2026: an "Improved Navigation … for NPCs of every size" early-access exists — not relevant to v1.)
- `CollectionService` tags and attributes: see §4.4.

---

## 13. Chat, text filtering, social, badges, teleports, localisation

Sources: [DOCS] `chat/*.md`, `ui/text-filtering.md`, `ui/temporary-limits.md`, `players/leaderboards.md`, `production/publishing/badges.md`, `production/promotion/invite-prompts.md`, `projects/teleport.md`, `reference/engine/classes/{TextChatService,TextChannel,TextChatCommand,TextService,TextFilterResult,SocialService,BadgeService,TeleportService,TeleportOptions,Players,GroupService,LocalizationService,DataModel}.yaml`, `reference/engine/datatypes/User.yaml`; [DUMP]; [WEB] DevForum "Introducing Scoped User Identifiers" (2026-06-10, topic 4677155), "Teleports to Private VIP Servers Are Now Allowed" (2026-10-28).

### 13.1 TextChatService

- `TextChatService.ChatVersion` ([RO] to scripts; set `TextChatService` in the place file — legacy `Chat` service is the old system), `CreateDefaultTextChannels` (true → creates `TextChatService.TextChannels.RBXGeneral`, `RBXSystem`, team channels), `CreateDefaultCommands` (true), `ChatTranslationEnabled`.
- `TextChannel`: `:SendAsync(message: string, metadata: string?)` `[Yields]` (client; sends as the local player; text is filtered by Roblox), **`:DisplaySystemMessage(systemMessage: string, metadata: string?)`** (client-only, local-only system line — fire a RemoteEvent to show it for everyone), `:AddUserAsync(userId)` `[Yields]` (server) → returns `(TextSource, boolean)`, event `MessageReceived(textChatMessage)`, callbacks `OnIncomingMessage` / `ShouldDeliverCallback` (server: return false to block delivery to a given `TextSource` — proximity/team radio logic). `TextSource.CanSend` (server-set mute), `TextSource.UserId`.
- **Team "radio" channel:** create a `TextChannel` under `TextChatService` on the server, `:AddUserAsync(userId)` for members; only added users see/send in it. Messages remain Roblox-filtered and respect each user's chat eligibility.
- `TextChatCommand`: `PrimaryAlias` (e.g. `"/dispatch"`), `SecondaryAlias`, `Enabled`, `AutocompleteVisible`; event `Triggered(originTextSource: TextSource, unfilteredText: string)` — parent under `TextChatService`; handle on the server and **do not rebroadcast the unfiltered text**.
- `TextChatService.SendingMessage` / `MessageReceived(textChatMessage)` (client), `OnIncomingMessage`, `OnBubbleAdded`, `OnChatWindowAdded` callbacks (client-side formatting: return `TextChatMessageProperties` with `PrefixText`/`Text` using rich text), `:CanUserChatAsync(userId)` `[Yields]`, `:CanUsersChatAsync(a, b)`, `:DisplayBubble(partOrCharacter, message)`. `TextChatMessage.Status: Enum.TextChatMessageStatus`.
- **Many users cannot chat at all** (2026 account tiers: chat is off by default for Roblox Kids, off for un-age-checked accounts; §15). Never make chat required for gameplay; canned "radio codes" (10-4, pursuit in progress…) as buttons work for everyone and need no filtering because they are developer-authored.
- "If Roblox detects players holding conversations through a text feature other than `TextChatService`, it temporarily limits text features in your game" ([DOCS] `ui/text-filtering.md`, `ui/temporary-limits.md`) → do not build custom chat on RemoteEvents.

### 13.2 Filtering user-entered text (licence plates, callsigns, garage names)

**Rule:** any player-authored text shown to anyone (including the author on another session) must go through Roblox filtering; unfiltered text gets the game removed.

```lua
-- Server
local ok, result = pcall(TextService.FilterStringAsync, TextService, rawText, player.UserId, Enum.TextFilterContext.PublicChat)
--   FilterStringAsync(stringToFilter: string, fromUserId: number, textContext: Enum.TextFilterContext = PrivateChat): TextFilterResult  [Yields]
if not ok then return rejectAndKeepOldValue() end           -- never fall back to showing raw text
local ok2, filtered = pcall(result.GetNonChatStringForBroadcastAsync, result)   -- text visible to everyone (plates) [Yields]
-- per-viewer variant: result:GetNonChatStringForUserAsync(toUserId)            -- strictness depends on the viewer
```

- `Enum.TextFilterContext`: `PublicChat`, `PrivateChat`. The remaining `TextFilterResult` methods are `GetNonChatStringForBroadcastAsync()` and `GetNonChatStringForUserAsync(toUserId)` (the chat-string variants are no longer in the non-deprecated API).
- Filter **on the server**, after submission (not per keystroke). Filter again **when loading saved text** from a DataStore (store the raw string + author id; filter at display time, because results depend on current rules and viewer) — the author must be online for `FilterStringAsync` to succeed with their UserId is the classic limitation (UNVERIFIED in current docs): on failure show a default plate.
- Filtered output replaces characters with `#`. For licence plates, reduce risk and filter load by constraining input to `[A-Z0-9 ]`, ≤ 7–8 chars, and still filter. Randomly generated letter plates can form words → the docs list "generates words from random characters" as a filter scenario; avoid vowels in generated plates or filter them.
- Also filter before using player text in `AudioTextToSpeech` (§9.3). `TextService:GetTextBoundsAsync(params: GetTextBoundsParams)` `[Yields]` / `GetTextSize(...)` measure text.

### 13.3 Players, thumbnails, friends, invites

- `Players:GetUserThumbnailAsync(userId: number, thumbnailType: Enum.ThumbnailType, thumbnailSize: Enum.ThumbnailSize): (contentUrl: string, isReady: boolean)` `[Yields]`; types `HeadShot`, `AvatarBust`, `AvatarThumbnail`; sizes `Size48x48`, `Size60x60`, `Size100x100`, `Size150x150`, `Size180x180`, `Size352x352`, `Size420x420`. No-yield alternative usable directly in `Image` properties: `"rbxthumb://type=AvatarHeadShot&id=<userId>&w=150&h=150"` (documented as supported by EditableImage loading; widely used; exact supported sizes UNVERIFIED here).
- `Players:GetNameFromUserIdAsync(userId)`, `:GetUserIdFromNameAsync(name)`, `:GetPlayerByUserId(userId)`, `:GetFriendsAsync(userId): FriendPages`; `player:IsFriendsWithAsync(userId)`, `player:GetFriendsOnlineAsync(max)`, `player:IsInGroupAsync(groupId)` (the non-`Async` names are [DEPR]). Group rank: `player:GetRankInGroup`/`GetRankInGroupAsync`/`GetRoleInGroup*` are all [DEPR] → **`GroupService:GetRolesInGroupAsync(userId, groupId)`** `[Yields]` (2026); `GroupService:GetGroupsAsync(userId)`, `:GetGroupInfoAsync(groupId)`.
- **Scoped user identifiers (2026, rolling out):** many signatures now take a `User` datatype (`Player.User`; `User.fromId`, `:ToString()`); user ids are becoming **per-experience ("domain") ids**. Roblox states "you do not have to do any code updates … DataStores migrations" for single-experience games; cross-experience sharing (progress, ban lists) is affected. For us: key all data by `player.UserId` inside one universe (all game-mode places in the same universe share the domain); do not assume a UserId means the same person in another universe or on the website.
- Invites: `SocialService:CanSendGameInviteAsync(player: Player, recipientId: number?): boolean` `[Yields]` then `SocialService:PromptGameInvite(player: Player, options: ExperienceInviteOptions?)` (client or server); `ExperienceInviteOptions`: `InviteUser: number`, `InviteMessageId: string`, `PromptMessage: string`, `LaunchData: string` (read on join via `player:GetJoinData().LaunchData`); event `GameInvitePromptClosed(player, recipientIds)`. Also `SocialService:PromptRateExperienceAsync()`, `GetUpcomingExperienceEventsAsync()`.
- `Players.BanningEnabled`, `Players:BanAsync({UserIds = {...}, Duration = seconds | -1, DisplayReason = "...", PrivateReason = "...", ApplyToUniverse = true, ExcludeAltAccounts = false})`, `:UnbanAsync`, `:GetBanHistoryAsync(userId)` — first-party ban API (server).

### 13.4 Teams and leaderstats

- `Teams` service with `Team` instances: `TeamColor: BrickColor`, `AutoAssignable: boolean`, `:GetPlayers()`, events `PlayerAdded/PlayerRemoved`. `Player.Team: Team?`, `Player.TeamColor`, `Player.Neutral`. Spawns: `SpawnLocation.TeamColor`, `.Neutral`, `.AllowTeamChangeOnTouch`.
- **leaderstats convention:** a `Folder` named exactly `leaderstats` parented to the `Player` (server-created), containing `IntValue`/`NumberValue`/`StringValue` children; each child shows as a column in the default player list (first few only; a child named with `IsPrimary` attribute/ordering details UNVERIFIED). Values are server-authoritative, replicate automatically. Keep it to 2–3 columns (e.g. Rank, Arrests, Cash).

### 13.5 Badges

`BadgeService:AwardBadgeAsync(userId, badgeId): boolean` `[Yields]` (server only; player must be in the server; **`AwardBadge` is [DEPR] → `AwardBadgeAsync`**), `:UserHasBadgeAsync(userId, badgeId): boolean` (cached; server for anyone, client for the local user), `:GetUserBadgesAsync(userId, {badgeIds})` (batch), `:GetBadgeInfoAsync(badgeId)` → `{Name, Description, IconImageId, IsEnabled}`. All can throw → `pcall`; rate-limited (roughly per-server budgets; exact numbers not in the pages read — UNVERIFIED). Creating badges: 5 free per 24 h per game, then 100 Robux each; creation/icons via Creator Hub or Open Cloud.

### 13.6 Teleports and server types

```lua
local opts = Instance.new("TeleportOptions")
opts.ReservedServerId = HttpService:GenerateGUID(false)     -- (2026) reserved server = any GUID you choose; reuse the same id to send more players to that server
opts:SetTeleportData({ mode = "PursuitRace" })              -- client-visible, untrusted: validate on arrival
local ok, result = pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player1, player2 }, opts)   -- server only; up to 50 players per call
--   TeleportAsync(placeId: number, players: {Player}, teleportOptions: TeleportOptions?): TeleportAsyncResult  [Yields]
```

- `TeleportOptions`: `ReservedServerId: string`, `ServerInstanceId: string` (a specific public server `JobId`), `VipServerId`, `ForcePublicServer`; `ShouldReserveServer` and `ReservedServerAccessCode` are **[DEPR]**, as are `TeleportService:ReserveServer/ReserveServerAsync`, `TeleportToPrivateServer`, `TeleportToPlaceInstance`, `TeleportPartyAsync` (all → `TeleportAsync`).
- Failures: `TeleportService.TeleportInitFailed(player, teleportResult: Enum.TeleportResult, errorMessage, placeId, teleportOptions)` — retry with backoff for `Flooded`/`Failure`. Teleports do not work in Studio.
- Arrival: server reads `player:GetJoinData()` → `{SourcePlaceId, SourceGameId, TeleportData, LaunchData, Members, ReferredByPlayerId}` (fields present only when applicable; `ReferredByPlayerId` = inviter's UserId — usable for referral rewards); `TeleportData` comes from the client → treat as untrusted (only trust it when `SourceGameId == game.GameId` and still validate); pass authoritative state through DataStore/MemoryStore keyed by user and a server-generated token.
- Server kind: `game.PrivateServerId == ""` → public; `~= ""` and `game.PrivateServerOwnerId ~= 0` → VIP/private server (owner's id); `~= ""` and `PrivateServerOwnerId == 0` → reserved server. `game.JobId` (unique per server; empty in Studio), `game.PlaceId`, `game.GameId` (universe), `game.PlaceVersion`.
- Game modes as separate places in one universe share DataStores, MemoryStores, MessagingService topics, passes/products. Each place is its own Rojo project/build + publish.

### 13.7 Localisation

- Automatic text capture/translation is configured in Creator Hub (Localization); GUI text is auto-translated on clients when `GuiBase2d.AutoLocalize = true` (default) and a `LocalizationTable` has entries. `ProximityPrompt.AutoLocalize`, `AudioTextToSpeech.AutoLocalize` likewise.
- Scripted: `LocalizationService:GetTranslatorForPlayerAsync(player): Translator` `[Yields]` (`GetTranslatorForPlayer` is [DEPR]), `Translator:Translate(contextInstance, sourceText)`, `Translator:FormatByKey(key, args)`; `LocalizationService.RobloxLocaleId` (client), `:GetCountryRegionForPlayerAsync(player)`.
- Build strings with whole-sentence templates and parameters (`"{1} arrests"`) rather than concatenation so they can be translated; keep numbers/units out of translated source strings; set `AutoLocalize = false` on labels showing player names, plates, numbers.

---

## 14. Performance guidance (official docs)

Sources: [DOCS] `performance-optimization/{design,identify,improve,test-on-hardware,monitor}.md`, `performance-optimization/microprofiler/*.md`, `physics/sleep-system.md`, `scripting/multithreading.md`, `workspace/streaming/*.md`, `reference/engine/classes/Stats.yaml`; [DUMP].

- **Audience hardware** ([DOCS] `test-on-hardware.md`): "The majority of Roblox players are on lower-spec mobile devices". Android ≈ 65% of a typical game's players; of those ~60% have **2–4 GB RAM**, ~35% 4–8 GB, ~5% > 8 GB; over half the player base is on devices scoring 10,000–20,000 Passmark. No fixed per-device memory limit is published — the OS kills the client under memory pressure; streaming is "the highest impact mechanism … to improve client memory usage". Budget for a 2–3 GB Android phone: design target ≤ ~1 GB client memory (our own target, not a Roblox number).
- **Frame rate:** default client cap 60 FPS, user-adjustable up to 240 FPS on Windows; mobile often 30 and below. Server heartbeat target is 60 Hz; heavier servers can buy more CPU via Extended Services for Compute.
- **Tools:** MicroProfiler (`Ctrl+F6` / `Cmd+F6`; `Ctrl+P` pause; works on device and for servers via the Developer Console), Developer Console (`F9` or `/console`: Log, Memory, Network, Scripts, DataStores, ServerJobs…), Render Stats (`Shift+F2`: draw calls/triangles), `Shift+F3`/`F5` summary/physics overlays (UNVERIFIED shortcuts), Creator Hub Performance/Crashes/Error dashboards, Open Cloud server-log endpoints (§16.3c). Add our own scopes: `debug.profilebegin("VehicleStep")` … `debug.profileend()`; tag allocations with `debug.setmemorycategory("Traffic")`.
- **`Stats` service** (read-only numbers for an in-game debug HUD/telemetry): `HeartbeatTime`, `FrameTime`, `PhysicsStepTime`, `RenderCPUFrameTime`, `RenderGPUFrameTime`, `SceneDrawcallCount`, `SceneTriangleCount`, `ShadowsDrawcallCount`, `UI2DDrawcallCount`, `InstanceCount`, `PrimitivesCount`, `MovingPrimitivesCount`, `ContactsCount`, `DataSendKbps`, `DataReceiveKbps`, `PhysicsSendKbps`, `PhysicsReceiveKbps`; `:GetTotalMemoryUsageMb()`, `:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.X)` (tags include `Instances`, `LuaHeap`, `Script`, `PhysicsCollision`, `BaseParts`, `GraphicsMeshParts`, `GraphicsParts`, `GraphicsTexture`, `Sounds`, `Gui`, `TerrainVoxels`, `Signals`, `GeometryCSG`, `GraphicsSlimModels`). `workspace:GetRealPhysicsFPS()`, `Player:GetNetworkPing()`.
- **Draw calls** dominate render cost. The engine **instances** identical meshes (same `MeshContent` + same texture/material/appearance) into one draw call → build the city from a small kit of repeated parts/meshes with shared materials; unique textures/`SurfaceAppearance` per building break instancing. Transparent parts, decals/`SurfaceGui`s, particles, and each shadow-casting light add draw calls. "Property changes to ParticleEmitters can have a dramatic impact".
- **Shadows/lights:** `BasePart.CastShadow = false` on small/interior/roadside clutter; `Light.Shadows = false` unless essential; limit `Range`/`Angle`; few lights. `Lighting.PrioritizeLightingQuality` chooses what degrades first.
- **Physics cost:** anchor everything static ("anchor all parts that don't need to be driven by physics"); `CanCollide = false`, `CanTouch = false`, `CanQuery = false` on non-interactive decoration (also removes them from raycasts — wheels' ground raycasts get cheaper and safer); minimise constraints/joints per mechanism; simple collision: `CollisionFidelity` = `Box`/`Hull` for meshes ("Precise… has the most expensive performance cost"; `PreciseConvexDecomposition` only where the shape matters, e.g. the track surface); `RenderFidelity = Automatic`/`Performance` for distant LOD. The docs' generic advice is adaptive stepping, but for racing-type physics they recommend `Fixed` (§2.1) — keep the number of simultaneously **awake** assemblies low instead.
- **Sleep system:** assemblies not moving/accelerating fall asleep and cost nothing; a sleeping assembly wakes on contact, constraint change, property/velocity writes, or ownership change. Parked/AI cars far from players should be anchored or left asleep (do not write velocities/forces every frame to idle cars — that keeps them awake). `workspace:GetNumAwakeParts()` to monitor.
- **Traffic AI at scale:** do not simulate full constraint-based cars for ambient traffic. Cheap tiers: (1) far: no instance, pure data on the road graph; (2) mid: one anchored model moved with `workspace:BulkMoveTo` or `PivotTo` along the lane (kinematic, no physics), on the client where possible (server sends lane id + distance + speed); (3) near/interactive: promote to a physical vehicle. Instance churn ("creation or removal of complex instance trees") is expensive → pool vehicle models.
- **Parallel Luau:** code under an `Actor` can run in parallel after `task.desynchronize()` or via `signal:ConnectParallel(fn)`; `task.synchronize()` returns to serial. In parallel phases only members tagged thread-safe may be used (`ts: "Safe"`/`"ReadSafe"` in `api-dump-min.json`: reads and `workspace:Raycast` are fine; **writes to instances are not**). Scripts in the same Actor never run concurrently with each other → one Actor per worker. Communicate with `Actor:SendMessage(topic, ...)` / `actor:BindToMessage(topic, fn)` / `BindToMessageParallel`, `SharedTable` for shared data; each Actor has its own Luau VM (separate `require` caches). Worth it for batched raycasts / lane-following maths over hundreds of AI vehicles on the **server** (also where `--!native` works); not worth it for the handful of physical cars, and it adds complexity that cannot be tested blind — design the traffic update as a pure function over arrays first, parallelise later behind the same interface.
- **Scripts:** disconnect connections you no longer need (connections on destroyed instances are cleaned up; connections on long-lived services/`Players` are not — classic leak: per-character connections not cleaned on respawn); avoid per-frame `Instance.new`/`FindFirstChild` chains/string building; cache service and child lookups; throttle UI text updates; avoid `while true do task.wait()` polling when an event exists.
- **Network:** property changes on replicated instances are sent to every client that has them streamed; unanchored moving parts replicate physics at the network owner's rate. Do cosmetic animation (wheel spin visuals, light bars, door swings) on clients. `UnreliableRemoteEvent` for high-rate state (≤ ~20–30 Hz), batched into `buffer`s.
- **Streaming/LOD:** §5. Keep unique-asset count and texture resolution low; texture memory is usually the largest client category.
---

## 15. Policy: Community Standards and publishing rules that touch a police-pursuit game

Sources: [WEB] Roblox Community Standards https://about.roblox.com/community-standards (fetched 2026-12-21); Restricted/Age-Restricted Content Policy https://en.help.roblox.com/hc/en-us/articles/15869919570708-Restricted-Content-Policy (linked, not fetched); Advertising Standards https://en.help.roblox.com/hc/en-us/articles/13722260778260-Advertising-Standards (linked, not fetched); Terms of Use https://en.help.roblox.com/hc/articles/115004647846 (linked, not fetched); [DOCS] `production/promotion/content-ratings.md`, `production/publishing/{kids-and-select,ip-guidelines,account-verification,publish-games-and-places}.md`, `production/monetization/paid-random-items.md`, `ui/text-filtering.md`, `audio/objects.md`.

### 15.1 Who can play a new game at all (2026 audience framework — read this first)

Accounts are tiered ([DOCS] `kids-and-select.md`): **Roblox Kids** (5–8; content Minimal/Mild; chat off by default), **Roblox Select** (9–15 or not yet age-checked; Minimal/Mild/Moderate; chat off until age-checked), **Roblox** (age-checked 16+; everything except Restricted).

- **To reach 16+ only:** account in good standing and ≥ 2 days old, creator age verification, and answering the age-restricted content question ("No" ⇒ rating "Content May Vary", released only to age-checked 16+).
- **To reach under-16s (the bulk of the audience) the creator/group owner must:** be in good standing; be verified (facial age estimation if < 18, government ID if 18+); have **2FA**; complete the full **Content Ratings Questionnaire** and get **Minimal, Mild or Moderate**; **either** hold Roblox Plus/Premium for 2 consecutive months **or** pay a one-time refundable publishing fee; and the game must pass **evaluation**: trial phase with age-checked 16+ users only → engagement analysis → safety review → threshold of **100 unique plays by highly engaged age-checked users within 60 days**. Progress is shown in Creator Hub ⟩ Publish Settings ⟩ Manage Audience. An expedited review option exists.
- Consequence for the roadmap: launch day reaches only age-checked 16+ players; the first-session experience must convert that small audience to unlock the rest. These are owner-account actions that cannot be automated.

### 15.2 Content maturity (questionnaire) — what a pursuit game must disclose

Rating descriptors ([DOCS] `content-ratings.md`): **Minimal** "occasional mild violence and/or light unrealistic blood"; **Mild** "repeated mild violence, heavy unrealistic blood, mild fear-based content, and/or mild crude humor"; **Moderate** "moderate violence, light realistic blood, moderate fear-based content, moderate crude humor, and/or unplayable gambling content"; **Restricted** (18+ verified only) strong violence, realistic blood, alcohol, strong language, romantic themes. Ratings now follow the IARC questionnaire.

Questionnaire categories: violence/blood/gore (who it is against — humans vs non-humans; realistic vs fantastical setting; style; frequency; how characters react), fear, sexuality, gambling, language, controlled substances, crude humor, digital purchases, social/communication; Roblox-specific: social hangout, free-form user creation, sensitive issues, cross-experience content, **AI interaction**, media sharing, continuous media feed/autoplay.

Design to stay **Minimal/Mild** (needed for Kids + Select reach): vehicle-vs-vehicle contact only; no weapons fired at people, no blood, no visible injury/death of human characters (suspects surrender/stop; no ragdolled bodies on the road), no pedestrians being run over (make pedestrians absent or un-hittable), no drugs/alcohol themes in dispatch calls (DUI call types would raise "controlled substance" questions — use neutral offences: speeding, reckless driving, stolen vehicle), no gambling-style mechanics, mild language only. Uploaded assets are moderated separately: "Realistic or excessive depictions of violence, blood, crude humor, or romantic themes may be moderated regardless of your game's content ratings."

### 15.3 Community Standards items relevant to police/pursuit themes

- **Real-World Sensitive Events:** "Roblox prohibits content that recreates or imitates real-world sensitive events; mocks the victims…; supports, glorifies, or promotes the perpetrators or outcome…", including acts of mass violence, specific real-world disasters/catastrophic accidents, human or civil rights violations, **sensational crimes**, and inflammatory border/territorial content. ⇒ fictional city, fictional agency, generic incidents; never recreate a real pursuit, shooting, riot, or named case; no protest/riot-control scenarios.
- **Political Figures and Entities:** no depiction of current/recent real government officials, candidates, parties, or desecration of political symbols ⇒ no real officials' names/likenesses, no real flags burning; keep agency insignia fictional.
- The standards text fetched contains **no rule specific to depicting police or law enforcement**; police role-play is a long-established genre on the platform. The applicable limits are the violence, sensitive-events, discrimination/harassment and regulated-goods rules. (Statement about genre prevalence is general knowledge, not from a policy page.)
- **Violent content and gore:** weapons/violence can exist, but not "extreme violence", torture, or "realistic or real-world depictions of extreme gore, graphic violence, or death".
- **Illegal and regulated goods/activities:** no depiction/promotion of drugs, alcohol, tobacco etc. (affects contraband-style call types and props).
- **Gambling:** simulated or real gambling activities are prohibited; only unplayable references allowed.
- **Directing users off-platform:** no external URLs or prompts to go to other sites/apps in-game, except through the Social Links feature on the game/group page (and only for eligible 16+ age-checked users). `PolicyService.AllowedExternalLinkReferences` is legacy (always empty) — do not render Discord/YouTube links or handles in-game.
- **Personal information / impersonation:** do not collect or display real names, contact info, locations; do not let players impersonate real agencies or people in ways that harm.
- **Cheating and scams, misleading content:** no misleading thumbnails/titles or fake rewards.
- **Advertising:** paid promotion or calls-to-action for off-platform brands are "Advertising" under the Advertising Standards (disclosure, eligibility) — avoid sponsored real-brand placements without the ad products.

### 15.4 Intellectual property: real vehicles, brands, agencies

- Community Standards → **Intellectual Property Violations**: Roblox removes infringing content on valid copyright/trademark takedown requests and "may also proactively delete or archive assets if we suspect that the content may be infringing". [DOCS] `ip-guidelines.md` describes trademark reporting (a trademark is "a name, logo, or design that identifies the source of goods").
- ⇒ No real car makes/models/badges/grille logos, no real police department names, seals, liveries or mottos, no real siren-manufacturer names, no real radio brand names, no real city/agency patches. Use original fictional manufacturers and model names, generic body styles, an invented city/state and agency. Avoid lookalike badges. Audio must be self-made or licensed (uploading someone else's siren recording is an IP risk as well as a moderation one).
- Name choice ("…RIDER") should be checked for trademark conflicts before launch (out of scope here).

### 15.5 Paid items, text, voice/TTS rules (cross-references)

- Paid random items: full odds disclosure + `ArePaidRandomItemsRestricted` gating; paid item trading gated by `IsPaidItemTradingAllowed` (§7.6). Subscriptions: no off-platform purchase steering; no extra tasks to unlock paid benefits. Rewarded ads: reward must be a developer product, ads must not disadvantage the player's character.
- User text: must be filtered with `TextService` before display; unfiltered text or a custom chat that bypasses `TextChatService` leads to takedown/temporary text limits (§13.1–13.2).
- **Text-to-speech:** "All text for `AudioTextToSpeech` objects must adhere to Roblox's Community Standards and Terms of Use"; input is filtered and output moderated; no violating content, and do not voice unfiltered player text. Generated TTS **assets** are attributed to the uploader's account for moderation. An experience with *unlimited* user↔AI conversation gets a Restricted rating; scripted TTS lines do not affect the rating.
- **Voice chat / speech-to-text:** optional platform features with their own eligibility (age-checked users); `AudioSpeechToText` audio must also comply with the standards. Not needed for v1.
- Data/privacy: honour right-to-be-forgotten requests (delete a user's DataStore keys on request — keep keys per-user and pass `userIds` metadata on writes; [DOCS] `cloud-services/data-stores/right-to-be-forgotten.md`).
---

## 16. Tooling: Rojo, Open Cloud publish, headless execution, asset upload

Sources: [DOCS] `projects/rojo/{index,fully-managed,partially-managed,syncback}.md`, `projects/file-based-workflows.md`, `cloud/guides/{usage-place-publishing,usage-assets}.md`, `reference/cloud/openapi.json`, `reference/cloud/{universes-api,assets}/v1.json`, `studio/{cli,mcp,mcp-open-cloud}.md`; [WEB] https://rojo.space/docs/v7/project-format/ , https://rojo.space/docs/v7/sync-details/ , https://rojo.space/docs/v7/properties/ ; DevForum "[Beta] Open Cloud Engine API for Executing Luau" (2024-09-25) https://devforum.roblox.com/t/beta-open-cloud-engine-api-for-executing-luau/3172185 , "[Beta] Game Server APIs for Team Test and Team Create" (2026-12-17) https://devforum.roblox.com/t/beta-game-server-apis-for-team-test-and-team-create/5035788 , "[Full Release] Luau Asset Creation APIs for Plugins, MCP, Open-Cloud" (2026-12-16) https://devforum.roblox.com/t/full-release-luau-asset-creation-apis-for-plugins-mcp-open-cloud/5035325 , "[Early Access Program] Headless Roblox Studio MCP" (2026-12-18) https://devforum.roblox.com/t/early-access-program-headless-roblox-studio-mcp/5038555 .

### 16.1 Rojo (community tool; Roblox's own docs now describe Rojo workflows and pin `rojo-rbx/rojo@7.7.1` in their `rokit.toml` example)

**Project file** (`default.project.json`):

| Field | Meaning |
|---|---|
| `name` (required) | project/place name |
| `tree` (required) | root Instance Description; for a place: `{"$className": "DataModel", ...}` |
| `servePort` (34872), `serveAddress`, `servePlaceIds`, `placeId`, `gameId` | live-sync settings |
| `globIgnorePaths` | globs to skip, e.g. `["**/*.spec.luau"]` |
| `emitLegacyScripts` (default **true**) | true → `*.server.luau` = `Script`, `*.client.luau` = `LocalScript`; false → both become `Script` with `RunContext` set (`Server`/`Client`) |

**Instance Description keys:** `$className` (optional when `$path` is given or the key is a known service name), `$path` (relative to the project file), `$properties`, `$attributes`, `$ignoreUnknownInstances` (default **false when `$path` is set, else true**; relevant to live sync only), and every other key = child instance named by the key.

**Property values:** *implicit* (Rojo infers the type from its bundled API database) or *explicit* (`{"TypeName": value}`; required for properties/classes newer than the Rojo build's database):

```json
{
  "name": "PATROLRIDER",
  "tree": {
    "$className": "DataModel",
    "Workspace": {
      "$className": "Workspace",
      "$properties": {
        "StreamingEnabled": true,
        "StreamingMinRadius": 64,
        "StreamingTargetRadius": 1024,
        "Gravity": 196.2,
        "PhysicsSteppingMethod": "Fixed",
        "SignalBehavior": "Deferred",
        "StreamingIntegrityMode": "PauseOutsideLoadedArea",
        "ModelStreamingBehavior": "Improved"
      }
    },
    "Lighting": { "$className": "Lighting", "$properties": { "ClockTime": 14 } },
    "SoundService": { "$className": "SoundService", "$properties": { "DefaultListenerLocation": "Camera", "RespectFilteringEnabled": true } },
    "ReplicatedStorage": { "$className": "ReplicatedStorage", "Shared": { "$path": "src/shared" } },
    "ServerScriptService": { "$className": "ServerScriptService", "Server": { "$path": "src/server" } },
    "StarterPlayer": { "$className": "StarterPlayer",
      "StarterPlayerScripts": { "$className": "StarterPlayerScripts", "Client": { "$path": "src/client" } } },
    "StarterGui": { "$className": "StarterGui", "$properties": { "ScreenOrientation": "LandscapeSensor" } }
  }
}
```

- Formats ([WEB] rojo properties page): **Enum** — implicit = the item **name string** (`"Face": "Front"`), explicit = `{"Enum": <integer value>}`; **Bool/number/String** plain JSON; **Vector3** `[x, y, z]`; **Color3** `[r, g, b]` floats 0–1 (not 0–255); **CFrame** implicit 12 numbers `[x,y,z, r00,r01,r02, r10,…]`; **UDim2**/**Vector2** arrays; **Content** string (`"rbxassetid://123"`); **Font** `{"family": "rbxasset://fonts/families/Michroma.json", "weight": "Regular", "style": "Normal"}`; **Tags** `["a","b"]`; **Attributes** `{"Foo": {"Bool": true}, "Bar": {"Vector3": [1,2,3]}}` (attribute values always explicit); explicit-only: **BrickColor** `{"BrickColor": 194}`, **NumberRange** `{"NumberRange": [min, max]}`, **NumberSequence**, **ColorSequence**, **PhysicalProperties** (`{"PhysicalProperties": "Default"}` or `{"density":…, "friction":…, "elasticity":…, "frictionWeight":…, "elasticityWeight":…}`). **`Ref` (instance references) is "Not implemented"** in project/meta/model JSON on that page — properties like `Model.PrimaryPart`, `Constraint.Attachment0`, `Wire.SourceInstance`, `ObjectValue.Value` cannot be set there → build such models **in code at runtime**, or ship them as `.rbxm`/`.rbxmx`.
- If a property is unknown to the pinned Rojo (new 2025–26 properties such as `Workspace.AuthorityMode`, `UseFixedSimulation`, `NextGenerationReplication`, `UseNewLuauTypeSolver`, `PlayerScriptsUseInputActionSystem`), the implicit form fails the build with an "unknown property" error; use the explicit form with the enum's integer value (e.g. `"AuthorityMode": {"Enum": 0}` for `Server`; `Enum.RolloutState.Enabled` = 2 — take values from `api-dump-min.json` order **only after confirming the numeric values** in `reference/engine/enums/*.yaml`). Whether a place file with unknown-to-Rojo properties round-trips is UNVERIFIED → validate with a Luau-execution probe that reads the property back.
- Non-scriptable (`[NS]`) properties can **only** be set this way (place file), never from scripts.

**File → instance mapping** ([WEB] sync-details; `.luau` and `.lua` are both accepted by current Rojo — Roblox's docs use `.luau`):

| File | Instance |
|---|---|
| directory | `Folder` (or the class given by `init.meta.json`'s `className`) |
| `Foo.server.luau` / `Foo.client.luau` / `Foo.luau` | `Script` / `LocalScript` / `ModuleScript` named `Foo` |
| `init.server.luau` / `init.client.luau` / `init.luau` in a directory | the **directory itself** becomes that script; other files become its children (only one init file per directory) |
| `Foo.model.json` | instance tree: `{"ClassName": "Folder", "Children": [{"Name": "Remote", "ClassName": "RemoteEvent"}, {"Name": "P", "ClassName": "Part", "Properties": {"Size": [4,4,4]}}]}` (note capitalised keys, no `$`) |
| `Foo.meta.json` next to `Foo.luau` / `init.meta.json` in a directory | `{"properties": {...}, "ignoreUnknownInstances": true, "className": "Tool"}` (`className` only in `init.meta.json`; not usable on `.rbxm/.rbxmx/.model.json`) — e.g. `{"properties": {"RunContext": "Client"}}` |
| `Foo.rbxm` / `Foo.rbxmx` | model file contents |
| `Foo.json` / `Foo.toml` | `ModuleScript` returning the data as a table |
| `Foo.txt` | `StringValue`; `Foo.csv` → `LocalizationTable` |
| `default.project.json` in a directory | nested project (must describe a model, not a place) |

**Commands:** `rojo build default.project.json -o build/place.rbxl` (binary; smaller/faster) or `-o build/place.rbxlx` (XML; diffable), `rojo serve` (live sync to the Studio plugin), `rojo sourcemap default.project.json -o sourcemap.json` (for luau-lsp), `rojo syncback` (place file → files; documented by Roblox). Rojo cannot write binary-only data (terrain voxels, CSG/`PartOperation` geometry, `MeshPart` physics data) from JSON — those come from `.rbxm` files or are generated at runtime. "The place publishing API doesn't update certain instance types (`EditableImage`, `EditableMesh`, `PartOperation`, `SurfaceAppearance`, `BaseWrap`)".

CI recipe from the docs: on PR `rojo build` + `stylua --check` + `selene`; on merge build and publish with Open Cloud.

### 16.2 Publishing a place file with Open Cloud

All calls: header `x-api-key: <key>`; keys are created at Creator Hub ⟩ Open Cloud ⟩ API Keys with per-API scopes restricted to the universe; **for publishing the key must be owned by a user, not a group** ("group-owned API keys can't be granted the publish permission").

| | Endpoint | Scope | Notes |
|---|---|---|---|
| **Current guide (2026)** | `PATCH https://apis.roblox.com/assets/v1/assets/{placeId}` — multipart form: `request={"assetId": {placeId}, "assetType": "Place", "published": true}` and `fileContent=@place.rbxl;type=application/octet-stream` (or `.rbxlx` with `type=application/xml`) | `universe:publish` (add `universe-places:write` to save a version without publishing) | **must set `"published": true`**, otherwise it only saves an unpublished version. Returns an operation: poll `GET https://apis.roblox.com/assets/v1/operations/{operationId}` until `done == true`. |
| **Legacy (still in the reference, marked BETA)** | `POST https://apis.roblox.com/universes/v1/{universeId}/places/{placeId}/versions?versionType=Published` (or `Saved`), body = raw file, `Content-Type: application/octet-stream` (`.rbxl`) or `application/xml` (`.rbxlx`) | `universe-places:write` | returns `{"versionNumber": N}`. The reference lists a size limit field of 10,485,760 bytes (10 MB) for this operation — a large generated city can exceed it; prefer `.rbxl` (binary) and procedural generation at runtime. |

- The place and universe must already exist (create the experience once in Creator Hub/Studio; there is no "create universe" call here). A newly published version only reaches **new** servers; `POST https://apis.roblox.com/cloud/v2/universes/{universeId}:restartServers` (scope `universe:write`) restarts running ones.
- Publishing a place file does **not** change experience-level settings (name, genre, maturity questionnaire, "Enable Studio Access to API Services", "Enable Mesh / Image APIs", passes/products): those are Creator Hub / other Open Cloud APIs.

### 16.3 Running Luau without Studio

**(a) Luau Execution API** — `STABLE`; one-shot script against a place version, in a fresh server with DataModel + engine API access:

| Step | Call |
|---|---|
| create | `POST https://apis.roblox.com/cloud/v2/universes/{universeId}/places/{placeId}/luau-execution-session-tasks` (head version) or `.../places/{placeId}/versions/{versionId}/luau-execution-session-tasks`; JSON body `{"script": "<luau source>", "timeout": "300s"}` (+ optional `binaryInput`, `enableBinaryOutput`) |
| poll | `GET https://apis.roblox.com/cloud/v2/<task path>` → `state`: `QUEUED`, `PROCESSING`, `CANCELLED`, `COMPLETE`, `FAILED`; on success `output.results` = the script's **return values** (JSON-serialisable only; instances come back as null); on failure `error.code` (`SCRIPT_ERROR`, `DEADLINE_EXCEEDED`, `OUTPUT_SIZE_LIMIT_EXCEEDED`, `INTERNAL_ERROR`) + `error.message` |
| logs | `GET https://apis.roblox.com/cloud/v2/<task path>/logs?view=FLAT|STRUCTURED` → every `print()`/warn is one entry (max page 10,000) |
| scopes | `universe.place.luau-execution-session:write` (create), `:read` (get/logs) |
| limits | create: **5 requests/minute** per key owner; get: 200/min; logs: 45/min; **10 concurrent tasks per place**; timeout default 5 minutes (configurable `timeout`); each task = new server (no state between tasks); binary input ≤ 100 MiB |

Semantics: "We launch a server, load the place, and execute the code"; **changes to the place are not saved**; DataStore/HttpService access is allowed (original block list removed) — so a test script can touch production data: use a test universe; `Script.Source` is readable. **Whether the place's own scripts auto-run, whether physics steps, and what `RunService:IsRunning()`/`IsStudio()` return in this context is UNVERIFIED** — first task to run should be a probe that returns those values and drops an unanchored part for 1 s. Asset creation (`AssetService:CreateAssetAsync`, `CreatePlatformContentAsync`) is allowed from Luau execution tasks as of 2026-12-16 → procedural meshes/images/TTS audio can be turned into real assets from CI.

**(b) Game Server API** — **beta (2026-12-17), paths marked EXPERIMENTAL**; a persistent Team Test (real playtest server: place scripts run) or Team Create server you can send many scripts to:

| Step | Call (base `https://apis.roblox.com/game-runtime/v1`) |
|---|---|
| start | `POST /universes/{universeId}/places/{placeId}/game-servers` (or `/places/{placeId}/versions/{placeVersion}/game-servers`), body `{"serverType": "TEAM_TEST"}` or `"TEAM_CREATE"` → `jobId` (may 404 for a few seconds after create; retry) |
| run script | `POST .../game-servers/{jobId}/tasks` body `{"script": "...", "timeoutSeconds": N}` |
| result / logs | `GET .../game-servers/{jobId}/tasks/{taskId}` (`state`, `output.results`, `error`), `GET .../tasks/{taskId}/logs` (message + severity; no stack traces yet), `GET .../tasks` |
| list / stop | `GET .../game-servers`, `GET .../game-servers/{jobId}`, `DELETE .../game-servers/{jobId}` |
| scopes | same as Luau execution: `universe.place.luau-execution-session:read` / `:write`; edit access to the place; Team Create needs a **user-owned** key |
| limits | start ≤ 1/s and 12/min; other calls 45/min; ≤ 5 concurrent Team Test servers per place; 1 Team Create server per place (shared with Studio); server stops after **3 minutes idle** |

`TEAM_CREATE` tasks can edit the live place and call `AssetService:SavePlaceAsync` (needs `universe:write` to save, `universe:publish` to publish; key scopes are *forwarded* to engine APIs — use least-privilege keys). This is the closest thing to "press Play" for a team without Studio: publish a build → start `TEAM_TEST` on that version → run assertion scripts (spawn a car, step, read speeds) → read logs. No simulated clients, so client scripts/UI/input are not exercised.

**(c) Live server logs** (BETA): `GET https://apis.roblox.com/server-management/v1/universes/{universeId}/places/{placeId}/versions/{versionNumber}/game-servers` and `.../game-servers/{jobId}/logs` (scope `universe:read`) — read prints/errors of real servers; `.../client-sessions/{sessionId}/logs` for client logs.

**(d) Studio itself:** command-line arguments are documented ([DOCS] `studio/cli.md`), a built-in **Studio MCP server** exists, and **headless Studio** (`--headless`, driven over MCP; Mac/Windows only; Early Access since 2026-12-18) can open, edit, playtest and save places without a window. Not available in a Linux container.

### 16.4 Uploading assets with the Open Cloud Assets API

- Create: `POST https://apis.roblox.com/assets/v1/assets` — multipart: `request={"assetType": "Audio", "displayName": "...", "description": "...", "creationContext": {"creator": {"userId": "<id>"}}}` (use `"groupId"` for group-owned) + `fileContent=@file;type=<content type>`. Scopes **`asset:read` + `asset:write`**. Returns `{"path": "operations/<operationId>"}`; poll `GET https://apis.roblox.com/assets/v1/operations/{operationId}` until `done`; `response.assetId` is the new id, plus moderation state.
- Update content: `PATCH https://apis.roblox.com/assets/v1/assets/{assetId}` (not available for Audio, Decal/Image, Mesh). Read: `GET /v1/assets/{assetId}?readMask=...`; versions: `GET /v1/assets/{assetId}/versions`; `POST /v1/assets/{assetId}:archive` / `:restore`.
- Supported types ([DOCS] `cloud/guides/usage-assets.md`):

| `assetType` | Files / content type | Restrictions |
|---|---|---|
| `Audio` | `.mp3` `audio/mpeg`, `.ogg` `audio/ogg`, `.wav` `audio/wav`, `.flac` `audio/flac` | ≤ 7 min; **via this API: 100 uploads/month if ID-verified, 10/month if not** (the general audio page says 2,000/100 per 30 days for imports — the Open Cloud table is the stricter, relevant one); cannot be updated |
| `Decal`, `Image` | `.png`, `.jpeg`, `.bmp`, `.tga` | < 8000×8000 px; upload as **`Image`** to get an id usable in texture/`ImageLabel` properties (a `Decal` upload creates a separate image asset whose id is what properties need); cannot be updated |
| `Model` | `.fbx` `model/fbx`, `.gltf` `model/gltf+json`, `.glb` `model/gltf-binary`, `.rbxm`/`.rbxmx` `model/x-rbxm` | imported as a `Model` of `MeshPart`s, uploaded as a package; "`.rbxm`/`.rbxmx` files edited outside of Roblox Studio might not upload or function" (so Rojo-built `.rbxm` is risky — FBX/glTF is the documented path for meshes) |
| `Mesh` | Roblox-internal mesh format only (re-upload of asset-delivery downloads) | not for authoring |
| `Animation` | `.rbxm`/`.rbxmx` | |
| `Video` | (see doc) | |

- Every uploaded asset goes through **moderation** before others can see/hear it (delay is not specified; usually minutes, can be longer; an asset can be rejected) — poll the operation / `moderationResult`, and never block gameplay on a fresh asset.
- Using an uploaded mesh in-game: the `Model` upload yields a model asset id → load once on the server with `InsertService:LoadAsset(assetId)` `[Yields]` (assets owned by the experience owner; `AssetService:LoadAssetAsync` also exists in the dump) or `AssetService:CreateMeshPartAsync(Content.fromAssetId(meshId), options)`; `MeshPart.MeshId` cannot be assigned by scripts.
- Other Open Cloud APIs worth knowing: developer products and game passes (`developer-products-api`, `game-passes` — create/update products from CI), data stores/ordered data stores v2, messaging (`POST /cloud/v2/universes/{id}:publishMessage`), memory-store flush, asset permissions API (grant an asset to a universe), badges, experience config. Scopes are per-API and listed in `reference/cloud/openapi.json` (`x-roblox-scopes`).

---

## 17. Gotchas that will bite a team coding blind

Each item was checked against the source in brackets; "§" points to the section with details. Items marked *(convention)* are long-standing engine behaviour that the current docs do not spell out — confirm each with a one-line probe the first time a headless run is available.

### A. A Rojo-built place is not a Studio template

1. **No template defaults.** `rojo build` produces raw engine defaults: no Baseplate, no `SpawnLocation`, no `Sky`/`Atmosphere`, `Lighting.GlobalShadows = false`, `Lighting.Brightness = 1`, `Workspace.SignalBehavior = Default` (= Immediate today), `PhysicsSteppingMethod = Default` (= **Adaptive**), `SoundService.DefaultListenerLocation = Default`, `StarterGui.ScreenOrientation = Sensor` (portrait allowed). Set every one of these explicitly in `default.project.json` and create spawn/sky/atmosphere in code or JSON. [DUMP defaults; §12.1, §16.1]
2. **`[NS]` (NotScriptable) properties can only be set in the place file** — `PhysicsSteppingMethod`, `SignalBehavior`, `UseFixedSimulation`, `NextGenerationReplication`, `ModelStreamingBehavior`, `UseNewLuauTypeSolver`, `TouchesUseCollisionGroups`, `LightingStyle` (docs: Properties-window only), `ServerScriptService.LoadStringEnabled`. Assigning them from a script throws. [DUMP tags]
3. **Rojo JSON cannot express instance references** (`Ref` "Not implemented"): `Model.PrimaryPart`, `Constraint.Attachment0/1`, `WeldConstraint.Part0/1`, `Wire.SourceInstance/TargetInstance`, `ObjectValue.Value`, `Beam.Attachment0/1`, `SurfaceGui.Adornee`. Build those objects in Luau, or ship `.rbxm`. [WEB rojo properties]
4. **Properties newer than the pinned Rojo's API database need explicit typed values** (`{"Enum": n}`, `{"Bool": true}`) or the build fails; implicit enum values are the item *name string*, explicit ones the *integer*. Rojo `Color3` is 0–1 floats, not 0–255. [WEB rojo; §16.1]
5. **`Instance.new()` defaults differ from Studio's Insert defaults**: `TextLabel.TextSize = 8`, `SurfaceGui.SizingMode = FixedSize` (800×600 canvas), `ScrollingFrame.CanvasSize = (0,0),(2,0)`, `Sound.Volume = 0.5`, `ProximityPrompt.RequiresLineOfSight = true`, `HingeConstraint.MotorMaxTorque = 0`. Set every layout/behaviour property yourself. [DUMP defaults]
6. **Publishing with Open Cloud: `"published": true` must be set** in the `PATCH /assets/v1/assets/{placeId}` request or only an unpublished version is saved; the API key must be user-owned; running servers keep the old version until restarted. [DOCS usage-place-publishing]

### B. Geometry and CFrames

7. **`Part.Shape = Cylinder` lies along the part's X axis** (`Size.X` = length, Y/Z = diameter). A wheel's axle is its X axis. [DOCS enums/PartType]
8. **`HingeConstraint` rotates about the attachments' X axis** (`Attachment.Axis`); `CurrentAngle` is measured between their Y axes (`SecondaryAxis`). `PrismaticConstraint`/`CylindricalConstraint` slide along `Attachment0`'s X; the cylindrical's spin axis is set by `InclinationAngle` (0 = same X axis, 90 = Y). Wrong attachment orientation = wheel spinning like a coin. [DOCS HingeConstraint, CylindricalConstraint, Attachment]
9. **Mixed units on constraints:** `TargetAngle`, `LowerAngle`, `UpperAngle`, `CurrentAngle` are **degrees**; `AngularVelocity`, `AngularSpeed`, `MotorMaxAcceleration` are **radians**/s(²). `BasePart.AssemblyAngularVelocity` is rad/s; `BasePart.Orientation`/`Rotation` are degrees; `CFrame.Angles` takes radians. [DOCS HingeConstraint]
10. **Actuators default to "off":** `ActuatorType = None`, `MotorMaxTorque = 0`, `ServoMaxTorque = 0`, servo `AngularSpeed = 0`, mover `AngularVelocity.MaxTorque = 0`, `SpringConstraint.Stiffness = 0` and `Damping = 0`. A constraint with defaults does nothing and raises no error. [DUMP defaults]
11. **A constraint/weld only works when both attachments/parts are set, parented under `Workspace`, and at least one side is unanchored.** `WeldConstraint` captures the relative offset at the moment both parts are assigned — position parts first. [DOCS mechanical-constraints]
12. **`CFrame.lookAt(at, lookAt, up = Vector3.yAxis)`** is the explicit constructor; `CFrame.new(pos, lookAt)` still exists (not tagged deprecated in the reference) but has no `up` control. Both degenerate when looking straight along the up vector — guard near-vertical directions. `CFrame * Vector3` transforms a point (includes translation); use `cf:VectorToWorldSpace(v)` for directions. `LookVector` is **−Z**; a part's `Front` face is −Z. [DOCS datatypes/CFrame; *(convention)* for −Z]
13. **`WedgePart`/`Part.Shape = Wedge` slope orientation** *(convention, UNVERIFIED in docs)*: slope rises toward +Z (Back). Verify once, then encode in one helper; never hand-place wedges by trial and error in different modules.
14. **`Vector3.Unit` / `vector.normalize` of a zero vector is NaN**, and NaN spreads silently into CFrames, velocities and attributes (a NaN `CFrame` can make a part vanish or break physics). Guard magnitudes; `x ~= x` / `math.isnan(x)` tests. [DOCS libraries/vector; security docs on NaN]
15. **`Model:PivotTo` / `PVInstance` pivots**: `SetPrimaryPartCFrame` is deprecated → `PivotTo`. A model without `PrimaryPart` pivots around `WorldPivot` (bounding box centre at creation). `Model:MoveTo` snaps upward out of collisions — not a teleport. [DUMP deprecations; §12.5]

### C. Physics and ownership

16. **Ownership decides who may push:** `ApplyImpulse*`, velocity writes, and constraint/force property changes take effect only on the peer that simulates the assembly (server for server-owned, the owning client otherwise). Called from the wrong side they silently do nothing. [DOCS BasePart]
17. **Seats do not reliably hand the driver ownership.** Documented case: the passenger who sat first owns the whole car. Always `SetNetworkOwner(driver)` on the seat's `Occupant` change, and `SetNetworkOwner(nil)`/Auto on exit. `SetNetworkOwner` throws on anchored assemblies (check `CanSetNetworkOwnership()`). [DOCS physics/network-ownership]
18. **`VehicleSeat.HeadsUpDisplay` defaults to true** (built-in speedo UI appears), and `VehicleSeat.Throttle`/`Steer` (integers) are deprecated/not replicated — read `ThrottleFloat`/`SteerFloat` or IAS. `MaxSpeed/Torque/TurnSpeed` do nothing for constraint cars. [DUMP; DOCS VehicleSeat]
19. **`Humanoid.Seated` passes `(active: boolean, currentSeatPart: BasePart?)`**; the seat part is `nil` on exit. `Seat.Occupant` is a `Humanoid`, not a `Player` (`Players:GetPlayerFromCharacter(humanoid.Parent)`). Seat re-sit cooldown ≈ 3 s per character per seat. [DOCS Humanoid, Seat]
20. **`Touched` needs physical movement and at least one unanchored part**; CFrame-moved/anchored parts do not fire it; it is reported by the network owner (spoofable on client-owned parts); `CanTouch` must be true on both. Prefer overlap queries or `BindToCollisionSummaries` on the simulating peer. [DOCS BasePart.Touched]
21. **Raycasts return `nil` on a miss, the direction vector's length is the range (max 15,000 studs), and shape casts ignore parts already overlapping at the start.** Exclude the car's own model in `RaycastParams`; parts with `CanQuery = false` are invisible to queries. On clients, unstreamed geometry does not exist → rays pass through. [DOCS WorldRoot]
22. **`PhysicsService` is deprecated** → `workspace:RegisterCollisionGroup` / `workspace:CollisionGroupSetCollidable`; `part.CollisionGroup = "Name"` (string), max 32 groups, group must be registered before `CollisionGroupSetCollidable` or it throws. Old `SetPartCollisionGroup`/`CreateCollisionGroup` tutorials are obsolete. [DOCS PhysicsService]
23. **Legacy body movers are deprecated** (`BodyVelocity`, `BodyGyro`, `BodyForce`, `BodyPosition`, `BodyAngularVelocity`, `BodyThrust`) → `LinearVelocity`, `AlignOrientation`, `VectorForce`, `AlignPosition`, `AngularVelocity`. Also deprecated: `FindPartOnRay*`, `Region3` queries, `Model:SetPrimaryPartCFrame`, `Model:BreakJoints/MakeJoints`. [DUMP]
24. **Client frame rate is not 60:** cap is user-adjustable up to 240 FPS on Windows and phones dip below 30. Anything integrated per frame must use the delta argument; framerate-dependent smoothing (`x += (t - x) * 0.1`) changes handling per device. [DOCS performance-optimization/identify]
25. **Massless parts only become massless when welded to a part with mass and when they are not the assembly root**; the root is chosen automatically (seats get the biggest multiplier). Set `RootPriority` on the chassis. A seated character adds its mass to the car. [DOCS assemblies, BasePart.Massless]
26. **Default gravity is 196.2 studs/s² (≈ 5.6 g at 0.28 m/stud).** Real-world spring/tyre numbers do not transfer; tune in studs and RMUs. [DOCS physics/units]

### D. Scripting semantics

27. **`wait`, `spawn`, `delay` are deprecated** → `task.wait/spawn/defer/delay`. `task.wait(n)` resumes on the first Heartbeat after `n` (never earlier, typically one frame later). [DOCS globals, libraries/task]
28. **Set `Parent` last** (`Instance.new(class, parent)` is explicitly discouraged for performance), and connect events **before** parenting when you need to see the first signals. [DOCS datatypes/Instance]
29. **`:Destroy()` locks `Parent`, disconnects every connection on the instance and its descendants, and recurses.** References you keep stay non-nil (and readable) — set them to nil. Connections you made on *other* long-lived objects (`Players`, `RunService`, services) are **not** cleaned up → disconnect them (per-character/per-vehicle cleanup list). `Instance.Destroying` fires first. [DOCS Instance:Destroy, performance improve.md]
30. **Code as if `SignalBehavior = Deferred`:** handlers run later in the frame, not inside the call that fired them; `event:Fire()` followed by reading state the handler sets is a bug; re-entrancy depth limit 10. `signal:Once(fn)`, `signal:Wait()`, `connection.Connected`, `connection:Disconnect()`. [DOCS scripting/events/deferred]
31. **`PlayerAdded` can fire before your script connects** (always in Studio solo tests): connect, then loop `Players:GetPlayers()`. Same for `CharacterAdded` vs `player.Character`, and for `CollectionService:GetInstanceAddedSignal` vs `GetTagged`. [DOCS players/leaderboards sample pattern; §4.5]
32. **`Player:LoadCharacter`, `MarketplaceService:GetProductInfo`, `BadgeService:AwardBadge`, `Player:IsInGroup/GetRankInGroup`, `Humanoid:ApplyDescription`, `TeleportService:ReserveServer` are all deprecated (2025–26 "Async" renames)** → `LoadCharacterAsync`, `GetProductInfoAsync`, `AwardBadgeAsync`, `IsInGroupAsync` / `GroupService:GetRolesInGroupAsync`, `ApplyDescriptionAsync`, `TeleportAsync` + `TeleportOptions.ReservedServerId`. Old names still run; lint for them. [DUMP]
33. **Every `…Async` method and every web-backed call can throw**: wrap in `pcall`, check both the success flag and a nil result, and retry with backoff. `pcall(obj.Method, obj, ...)` or `pcall(function() return obj:Method(...) end)` — not `pcall(obj:Method(...))`. [DOCS data-stores error codes]
34. **`WaitForChild` without a timeout can hang forever under streaming**, and on the client nothing in `Workspace` is guaranteed to exist; `ReplicatedStorage` content is safe to index only after it has replicated (scripts in `ReplicatedFirst` run before that). Server scripts never need `WaitForChild` for instances that exist at edit time. [DOCS scripting/attributes replication order, streaming techniques]
35. **Attributes cannot hold tables, instances or EnumItems**; names ≤ 100 chars, no spaces; under Server Authority only 64 per instance and strings ≤ 50 chars replicate. Remotes deep-copy tables, drop metatables, turn non-string keys into strings, and break on mixed/holey tables. [DOCS studio/properties, Instance:SetAttribute, events/remote]
36. **NaN/inf/negative/huge values from clients pass naive checks** (`NaN < 0` and `NaN > max` are both false). Validate type, finiteness, range, ownership, distance and rate on every remote; never call `RemoteFunction:InvokeClient` (a client can make the server yield forever). `UnreliableRemoteEvent` silently drops payloads > 1,000 bytes. [DOCS security/client-server-boundary, events/remote]

### E. Data and money

37. **`UpdateAsync`'s callback cannot yield, may run several times, and returning `nil` cancels the write**; `GetAsync` is cached for 4 s; values must be JSON-safe UTF-8 (no `Vector3`/`Color3`/`Instance`/NaN, no mixed tables); `OrderedDataStore` values are integers; `GetSortedAsync` budget is only `5 + players×2` per minute per server. `BindToClose` gives 30 s total. [DOCS GlobalDataStore, error-codes-and-limits, DataModel]
38. **Studio shares production DataStores** (when API access is enabled) and blocks them otherwise; MemoryStores are isolated. Never run test code against the live universe's keys; never fall back to an in-memory mock on a live server. [DOCS data-stores/index, memory-stores/index]
39. **`ProcessReceipt` must be idempotent on `PurchaseId`, return `PurchaseGranted` only after the grant is durably saved, and tolerate running on two servers at once**; with no handler set, purchases are auto-acknowledged and lost. Do not grant from `PromptProductPurchaseFinished`. [DOCS MarketplaceService.ProcessReceipt]
40. **Pass ownership is no longer permanent truth** (free trials since 2026-12-02, refunds): `UserOwnsGamePassAsync` is true during a trial and `PromptGamePassPurchaseFinished` fires with `true` when a trial starts. Never persist "owns pass"; use `GetPassOwnershipAsync(...).Owned` before permanent grants. [DOCS passes.md]
41. **Analytics events are dropped in Studio and from clients**; `transactionType` and custom-field values are strings (`.Name`), custom-field keys are `Enum.AnalyticsCustomFieldKeys.X.Name`. [DOCS analytics]

### F. Audio, UI, input

42. **`AudioPlayer.Asset`, not `AssetId`**; an `AudioPlayer` alone is silent — it needs a `Wire` to an `AudioDeviceOutput` (2D) or to an `AudioEmitter` **plus** a listener→output chain (3D); set `SoundService.DefaultListenerLocation = Camera`. `AudioPlayer:Stop()` does not rewind. `AudioTextToSpeech.VoiceId` is a string, has `Pause()` but no `Stop()`, 300-char limit, `1 + 6×CCU` requests/min per experience, and `AutoLocalize` defaults to true (it will translate your English radio lines). [DOCS audio/objects, AudioTextToSpeech]
43. **Audio assets must be permitted for the experience**; a private or unmoderated asset id fails silently in production. There are no built-in engine/siren sounds (only 11 character sounds under `rbxasset://sounds/`). `AudioStreamWriter` (procedural PCM) is Studio-only. [DOCS audio/assets, AudioStreamWriter; MANIFEST]
44. **`ScreenGui.ResetOnSpawn` defaults to true** (HUD rebuilt and scripts' references/connections lost on every respawn) and `ScreenInsets` defaults to `CoreUISafeInsets`; put full-bleed backgrounds in a separate ScreenGui with `ScreenInsets = None`. `StarterGui:SetCore(...)` throws until core scripts register → retry with `pcall`. Buttons: use `Activated`, not `MouseButton1Click`. [DOCS ScreenGui, LayerCollector, StarterGui:SetCore]
45. **`UserInputService.InputBegan` fires for UI/typing too** — return when `gameProcessedEvent` is true. `TouchEnabled` does not mean "mobile"; use `UserInputService.PreferredInput`. Under Server Authority, gameplay input must come from `InputAction`s, not UIS events. [DOCS UserInputService, server-authority]
46. **Player-derived strings in RichText must be escaped** (`<`, `>`, `&`, quotes) and **must be filtered** (`TextService:FilterStringAsync` → `GetNonChatStringForBroadcastAsync`) before anyone else sees them — including licence plates and names read back from DataStores. [DOCS ui/rich-text, ui/text-filtering]
47. **`Highlight`: max 255 per client and disabled ones still occupy slots; `SurfaceGui`/`BillboardGui` buttons only receive input when the GUI lives under `PlayerGui` (with `Adornee` set).** [DOCS Highlight, ui/in-experience-containers]
48. **`Lighting.Technology` is deprecated and script-inaccessible** → `Lighting.LightingStyle` (`Realistic`/`Soft`) + `PrioritizeLightingQuality`. Tutorials saying "set Technology to Future" are obsolete. `Clouds` must be parented to `Terrain`. [DOCS Lighting, environment/clouds]

### G. Platform / process

49. **`MeshPart.MeshId` cannot be set from scripts**; `SpecialMesh.MeshId` can (visual only, box collision). Runtime meshes come from `AssetService:CreateMeshPartAsync`, `GeometryService`, or `EditableMesh` (which **fails in published games until "Enable Mesh / Image APIs" is turned on**, and is memory-budgeted on clients). [DUMP; DOCS EditableMesh]
50. **Under Server Authority, bound simulation functions may only touch Simulation-Access members; `Destroy()` and re-parenting throw there; time must come from `time()`;** clients own nothing. Switching `AuthorityMode` is not a late toggle unless the controller was written for it. [DOCS projects/server-authority]
51. **Open Cloud Luau execution does not save place changes and can reach production DataStores**; each task is a fresh server (no shared state), 5 creates/minute, 10 concurrent per place. Game Server API tasks on `TEAM_CREATE` servers *do* edit the live place and inherit the API key's scopes. [WEB DevForum; openapi.json]
52. **A new experience is visible only to age-checked 16+ users until the owner completes verification, 2FA, the full maturity questionnaire, the Plus/Premium-or-fee requirement, and the game passes the 100-engaged-plays evaluation.** Chat is unavailable to many accounts — never gate gameplay on it. [DOCS kids-and-select, content-ratings]
53. **`PolicyService.AllowedExternalLinkReferences` is legacy (always empty)** and off-platform links are prohibited in-game; **paid random items need exact odds disclosure and a `ArePaidRandomItemsRestricted` gate.** [DOCS PolicyService, paid-random-items; Community Standards]
54. **Very new Luau syntax (`const`, `if local`, value `export`, classes) and new-solver-only type features may not parse in StyLua/selene/older luau-lsp** — one unparsable file blocks linting of that file entirely. Stick to §1.2 syntax until the toolchain is verified. [LUAU 2026 recaps; DOCS luau/variables]
55. **User ids are becoming per-experience ("scoped")** — fine inside one universe, but do not exchange ids with other experiences or external tools without the upcoming linking APIs. [DOCS datatypes/User; DevForum 4677155]

---

## Appendix A — 2025–26 renames and deprecations (lint list)

Old names still exist and run (tagged Deprecated in [DUMP] unless noted); write the new ones.

| Old | New |
|---|---|
| `Player:LoadCharacter()` | `Player:LoadCharacterAsync()` |
| `Player:LoadCharacterWithHumanoidDescription()` | `Player:LoadCharacterWithHumanoidDescriptionAsync()` |
| `Player:IsInGroup()`, `:IsFriendsWith()`, `:GetFriendsOnline()` | `:IsInGroupAsync()`, `:IsFriendsWithAsync()`, `:GetFriendsOnlineAsync()` |
| `Player:GetRankInGroup()`, `:GetRoleInGroup()` (and their `Async` forms) | `GroupService:GetRolesInGroupAsync(userId, groupId)` |
| `Players:GetHumanoidDescriptionFromUserId()`, `:CreateHumanoidModelFromUserId()` … | `…Async` forms |
| `Humanoid:ApplyDescription()`, `:PlayEmote()` | `Humanoid:ApplyDescriptionAsync()`, `:PlayEmoteAsync()` |
| `MarketplaceService:GetProductInfo()`, `:PlayerOwnsAsset()`, `:PlayerOwnsBundle()` | `:GetProductInfoAsync()`, `:PlayerOwnsAssetAsync()`, `:PlayerOwnsBundleAsync()` |
| `MarketplaceService:PromptPremiumPurchase()` | `:PromptRobloxSubscriptionPurchase()` |
| `BadgeService:AwardBadge()`, `:UserHasBadge()` | `:AwardBadgeAsync()`, `:UserHasBadgeAsync()` |
| `TeleportService:ReserveServer()` / `:ReserveServerAsync()` / `:TeleportToPrivateServer()` / `:TeleportToPlaceInstance()` / `:TeleportPartyAsync()` | `:TeleportAsync(placeId, players, teleportOptions)` |
| `TeleportOptions.ShouldReserveServer`, `.ReservedServerAccessCode` | `TeleportOptions.ReservedServerId` (your own GUID) |
| `PhysicsService:RegisterCollisionGroup()` etc. (whole service deprecated in docs) | `workspace:RegisterCollisionGroup()`, `workspace:CollisionGroupSetCollidable()` … |
| `PhysicsService:SetPartCollisionGroup()`, `:CreateCollisionGroup()` | `part.CollisionGroup = name`, `workspace:RegisterCollisionGroup()` |
| `RaycastParams.FilterDescendantsInstances` + `FilterType` (superseded in docs, still valid) | `RaycastParams.ExcludeInstances` / `IncludeInstances` |
| `Lighting.Technology` | `Lighting.LightingStyle` + `Lighting.PrioritizeLightingQuality` |
| `HapticService:SetMotor()` (whole service superseded in docs) | `HapticEffect` instances |
| `AudioPlayer.AssetId` | `AudioPlayer.Asset` |
| `Sound`, `SoundGroup`, `SoundEffect` ("discouraged", not deprecated) | `AudioPlayer` + `Wire` + `AudioEmitter`/`AudioDeviceOutput` + `Audio*` effects |
| `UserInputService.ModalEnabled` | `GuiService.TouchControlsEnabled` |
| `GuiService:IsTenFootInterface()` | `GuiService.ViewportDisplaySize` |
| `UserInputService:GetLastInputType()` (still valid) | `UserInputService.PreferredInput` for UI decisions |
| `InputAction:Fire()` | `InputBinding:Fire()` |
| `LocalizationService:GetTranslatorForPlayer()` | `:GetTranslatorForPlayerAsync()` |
| `ContentProvider:Preload()` | `ContentProvider:PreloadAsync()` |
| `AssetService:CreateAssetAsync()` / `CreateAssetVersionAsync()` (still valid) | `AssetService:CreatePlatformContentAsync()` |
| `Model:SetPrimaryPartCFrame()`, `:GetPrimaryPartCFrame()` | `Model:PivotTo()`, `:GetPivot()` |
| `RunService.RenderStepped`, `.Stepped` (superseded in docs, not tagged) | `RunService.PreRender`, `.PreSimulation` |
| `BodyVelocity`, `BodyGyro`, `BodyForce`, `BodyPosition`, `BodyAngularVelocity`, `BodyThrust` | `LinearVelocity`, `AlignOrientation`, `VectorForce`, `AlignPosition`, `AngularVelocity`, `VectorForce` |
| `VehicleSeat.Throttle`, `.Steer` | `VehicleSeat.ThrottleFloat`, `.SteerFloat` |
| `wait()`, `spawn()`, `delay()` | `task.wait()`, `task.spawn()`/`task.defer()`, `task.delay()` |
| `AnalyticsService:FireCustomEvent()` etc. | `AnalyticsService:LogCustomEvent()` etc. |
| `GlobalDataStore:OnUpdate()`, `DataStore:RemoveVersionAsync()` | (none; use MessagingService / versions API) |
| Premium engagement-based payouts | Creator Rewards program (non-API) |
| Place publish `POST /universes/v1/{universeId}/places/{placeId}/versions` (still in reference, BETA) | `PATCH /assets/v1/assets/{placeId}` with `"assetType": "Place", "published": true` |

Unverified items are marked **UNVERIFIED** inline (search this file for that word: each is a candidate for the first headless probe run).
