# Tests

Offline tests run real game modules inside **Lune** with a small Roblox emulation
(`tests/harness/Env.luau`). They are the only executable verification available without Roblox Studio.

```
tools/check.sh            # build + type check + all tests
tools/check.sh test       # build + tests
tools/check.sh test traffic   # only spec paths containing "traffic"
tools/check.sh analyze    # type check only
VERBOSE=1 tools/check.sh test core   # also print game output and errors as they happen
```

## Writing a spec

`tests/specs/<area>/<Name>.spec.luau` returns `function(t)`:

```lua
return function(t)
	local expect = t.expect
	local env

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })      -- fresh DataModel, clock at 0, empty module cache
	end)

	t.describe("Thing", function()
		t.it("does something", function()
			local Thing = env.require("ReplicatedStorage/Shared/Area/Thing")
			expect(Thing.double(2)).toBe(4)
		end)
	end)
end
```

Matchers: `toBe`, `toEqual` (deep), `toBeNear(value, eps)`, `toBeTruthy`, `toBeFalsy`, `toBeNil`,
`toBeGreaterThan`, `toBeGreaterOrEqual`, `toBeLessThan`, `toBeLessOrEqual`, `toBeBetween(lo, hi)`,
`toBeFinite`, `toBeType`, `toContain`, `toHaveLength`, `toThrow(pattern?)`, and `.never.<matcher>`.

`t.describe`, `t.it`, `t.skip`, `t.beforeEach`, `t.afterEach`, `t.newEnv(options)`,
`t.load("sim/Helper")` (loads the Lune helper module `tests/sim/Helper.luau`; call it at the top of the
spec function),
`t.expectErrors()` (call inside a test that intentionally triggers errors in spawned threads; otherwise
any unhandled error in a spawned thread fails the test).

## The environment (`env`)

| Call | Purpose |
|---|---|
| `env.require(path or instance)` | load a ModuleScript from the built place, e.g. `"ServerScriptService/Server/Services/TrafficService"` |
| `env.find(path)` | resolve an instance by path |
| `env.game`, `env.workspace`, `env.roblox` | DataModel, Workspace, Lune's `roblox` library (`env.roblox.Vector3`, `.Instance`, `.Enum`, …) |
| `env.advance(dt, steps?)` | advance the virtual clock; runs due `task.wait/delay` timers and fires `Stepped`, `PreSimulation`, `PostSimulation`, `Heartbeat` (plus `PreRender`/`RenderStepped` and render-step bindings on the client) once per step |
| `env.flush()` | run deferred tasks and due timers without advancing time |
| `env.clock()`, `env.serverTime()` | virtual `os.clock()` / `workspace:GetServerTimeNow()` |
| `env.addPlayer(name?, userId?)`, `env.removePlayer(player)` | fake players (fires `PlayerAdded` / `PlayerRemoving`); on the client the first one becomes `LocalPlayer` |
| `env.fireRemote(name, player, ...)` | server: simulate a client firing a remote |
| `env.invokeRemote(name, player, ...)` | server: simulate a client invoking a RemoteFunction; returns what the client would get |
| `env.sent(name?, player?)`, `env.lastSent(name, player?)`, `env.clearSent()` | server → client sends recorded as `{ name, player, args }` |
| `env.receive(name, ...)` | client: simulate the server firing a remote |
| `env.fired(name?)`, `env.clearFired()` | client → server sends |
| `env.onInvoke(name, handler)` | client: stub the result of `InvokeServer` |
| `env.signal(instance, "EventName")` | the shim behind an engine event, so a test can `:Fire(...)` it |
| `env.setRaycast(fn)` | replace `workspace:Raycast` & shape casts (default: ground plane at y = 0) |
| `env.setGlobal(name, value)` | inject a global into modules loaded afterwards |
| `env.boot()` | run the real entry script for this side (`Main.server` / `Main.client`) |
| `env.errors()`, `env.warnings()`, `env.prints()` | captured output |

## What the emulation does and does not do

- **Does**: reject unknown properties and wrong value types on Instances (Lune checks writes against the
  Roblox reflection database); run `task.spawn/defer/delay/wait/cancel` on a virtual clock; provide
  `Random`, `TweenInfo`, `RaycastParams`, `OverlapParams`, `DateTime`; shim the common service methods
  (RunService, Players, CollectionService, PhysicsService, TweenService, Debris, HttpService,
  UserInputService, ContextActionService, StarterGui, GuiService) and remotes.
- **Does not**: simulate physics, collisions, rendering, layout or sound; fire any engine event on its own
  (`Touched`, `ChildAdded`, property-changed, attribute-changed never fire unless the test fires them);
  derive computed properties. Reading `Position`, `Orientation`, `WorldCFrame`, `AssemblyMass`,
  `AbsoluteSize`, `TextBounds`, `ViewportSize`, `IsPlaying` etc. fails unless the test (or game code)
  assigned them first — game code uses `CFrame` / `GetPivot` / `PivotTo`.
- `WaitForChild` returns immediately (`FindFirstChild`). `Tween:Play()` applies the goal instantly.
- Lune file IO yields to Lune's scheduler, so never call Lune `fs`/`net`/`process` from inside a test body.

Area-specific engine shims go in `tests/harness/ext/<area>.luau`, each returning
`{ install = function(Env) Env.extend(function(ctx) ... end) end }` (see `Env.extend`; `ctx` offers
`defineMethods`, `defineEvents`, `defineCallback`, `instanceSignal`, `newSignal`, `state`, `roblox`).

Service mocks that are not part of the core harness (DataStores, MemoryStore, Marketplace, Analytics,
TextService, …) live in `tests/harness/Services.luau` and register through `Env.extend`.

## Vehicle dynamics

The chassis is a pure step function, so its behaviour is tested numerically against a small rigid-body
integrator (`tests/sim`) on flat ground: acceleration, top speed, braking, cornering and stability across
frame rates. Those numbers validate the model's maths, **not** Roblox's physics engine — in-engine feel
remains a manual check (`docs/TESTING.md`).
