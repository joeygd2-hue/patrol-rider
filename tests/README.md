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
- `CollectionService:AddTag/HasTag/RemoveTag(instance, tag)` fail in the harness (Lune's own `Instance:AddTag`
  shadows them): game code and tests use `instance:AddTag(tag)` etc. (ARCHITECTURE §2, rule 12b).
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

## Service mocks (`env.services`)

`tests/harness/Services.luau` replaces the Roblox cloud services with in-memory mocks. They are installed
for every spec, start empty for each `t.newEnv()`, run on the virtual clock and are strict: a
non-serialisable DataStore value, a yielding `UpdateAsync` transform, an `EnumItem` where the API wants a
string, a wrong argument type — all throw, as (or more loudly than) the engine would. Game code reaches them
the normal way (`game:GetService("DataStoreService")` …); a spec steers them through `env.services`.
`tests/specs/backend/ServiceMocks.spec.luau` pins the behaviour described here.

| Mocked service | Implemented surface |
|---|---|
| `DataStoreService` | `GetDataStore`, `GetOrderedDataStore`, `GetRequestBudgetForRequestType`; stores: `GetAsync`, `SetAsync`, `UpdateAsync` (transform gets a copy + key info, may not yield, `nil` cancels, can be re-run), `IncrementAsync`, `RemoveAsync`; ordered: `GetSortedAsync` → pages with `GetCurrentPage`, `IsFinished`, `AdvanceToNextPageAsync`. 50-character names/keys, 4 MB values, integers only in ordered stores. `DataStoreOptions:SetExperimentalFeatures`, `DataStoreSetOptions:SetMetadata`. |
| `MemoryStoreService` | `GetSortedMap`, `GetHashMap`: `SetAsync`, `GetAsync`, `UpdateAsync`, `RemoveAsync`, `GetSizeAsync`, sorted `GetRangeAsync`; mandatory expiration on the virtual clock. |
| `MessagingService` | `PublishAsync`, `SubscribeAsync` loopback (delivered on a later scheduler step, never inside the publish call); 80-character topics, 1 kB messages. |
| `MarketplaceService` | `UserOwnsGamePassAsync`, `GetPassOwnershipAsync`, `GetProductInfoAsync` (+ deprecated `GetProductInfo`), `PromptGamePassPurchase`, `PromptProductPurchase`, the `ProcessReceipt` callback property, `PromptGamePassPurchaseFinished` / `PromptProductPurchaseFinished` signals. |
| `AnalyticsService` | `LogOnboardingFunnelStepEvent`, `LogFunnelStepEvent`, `LogEconomyEvent`, `LogProgressionEvent` (+ Start/Complete/Fail), `LogCustomEvent`, `LogJourneyEvent` with the signatures of `research/05` §8; every call is validated and recorded. |
| `TextService` | `FilterStringAsync` → result with `GetNonChatStringForBroadcastAsync` / `GetNonChatStringForUserAsync`; the author must be in the server. |
| `BadgeService` | `AwardBadgeAsync`, `UserHasBadgeAsync`, `GetBadgeInfoAsync`. |
| `PolicyService` | `GetPolicyInfoForPlayerAsync`. |

Control surface:

| Call | Purpose |
|---|---|
| `env.services.dataStores.setApiAccess(false)` | every request fails with Studio's "403 … API access is not enabled" error |
| `.setLatency(seconds)` | each request takes this long on the virtual clock (default 0: completes without yielding) |
| `.failNext(n, filter)`, `.failAll(filter)`, `.clearFailures()` | throw before touching the store; `filter` is a method name or `{ method, store, key, message, predicate }` |
| `.failAfterWrite(n, filter)` | apply the write, then throw (reply lost) |
| `.setConflicts(n)` | the next `n` `UpdateAsync` calls run their transform twice |
| `.setBudget("OrderedWrite", n)` | value `GetRequestBudgetForRequestType` reports; requests count it down |
| `.get(store, key, opts)`, `.entry(...)`, `.set(...)`, `.remove(...)`, `.keys(store, opts)`, `.storeNames()` | read / seed raw data (`opts = { ordered = true }` for ordered stores); `set` bypasses validation so corrupt data can be planted |
| `.calls(method?, store?)`, `.clearCalls()` | request log `{ method, store, key, time }` |
| `env.services.memoryStores.setLatency / failNext / calls` | same ideas for memory stores |
| `env.services.messaging.published(topic?)`, `.publish(topic, data)`, `.setDelay(s)`, `.failNext(n)`, `.topics()` | inspect publishes, deliver a message "from another server" |
| `env.services.marketplace.grantPass(userId, passId)`, `.startTrial`, `.revokePass` | pass ownership (`startTrial`: owned but `Owned = false`) |
| `.finishPassPrompt(player, passId, purchased)` | grant + fire `PromptGamePassPurchaseFinished` |
| `.simulateReceipt({ PlayerId, ProductId, PurchaseId?, CurrencySpent? })` → `decision, receipt` | call the game's `ProcessReceipt` (may yield); same `PurchaseId` = replay |
| `.replayPending(userId)`, `.receipts()`, `.prompts()`, `.setProductInfo(id, info)`, `.failNext(n, method)`, `.failAll`, `.clearFailures`, `.setLatency`, `.calls(method?)` | receipts not yet granted are re-delivered like on a join |
| `env.services.analytics.calls(method?, player?)`, `.clear()` | recorded `Log*` calls with named arguments (`flowType`, `transactionType`, `amount`, `step`, `eventName`, `customFields`, …) |
| `env.services.text.setBadWords(list)`, `.failFilter(n)`, `.failBroadcast(n)`, `.setLatency(s)`, `.setRequireOnline(bool)`, `.calls()` | filter behaviour |
| `env.services.badges.has(userId, badgeId)`, `.give`, `.failNext`, `.calls(method?)` | badges |
| `env.services.policy.set(userId, fields)`, `.failNext(n)`, `.calls()` | policy overrides |
| `env.services.shutdown(opts?)`, `env.services.closed()` | fire `PlayerRemoving` for everyone (unless `opts.keepPlayers`) and start the `game:BindToClose` callbacks; advance the clock, then `closed()` tells whether they all returned |

Two behaviours worth knowing: `Services.install` makes `task.wait()` / `task.wait(0)` resume on the
**next** `env.advance` step, as Roblox resumes them on the next frame (the base scheduler used to run them
again in the same pass, so `while busy do task.wait() end` spun forever; `docs/BUGS.md` B-002); and the
virtual `os.clock()` starts at 0, so ProfileStore's 6-second message debounce applies at the start of a
spec (B-007). Backend specs boot services through `tests/specs/backend/support/Backend.luau`
(`Backend.start(t, { datastore, services, configure })`), which also sets
`AnalyticsService.sendInStudio = true` so analytics reach the mock.

Backend specs that need the persistent path set `GameConfig.Debug.MockDataInStudio = false` before the
services load (the harness reports `RunService:IsStudio() == true`); with the default `true`, `DataService`
uses its in-memory backend and never touches the DataStore mock.
