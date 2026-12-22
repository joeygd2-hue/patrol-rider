---
aliases: [Promise, evaera Promise, roblox-lua-promise]
tags:
  - roblox-dev
  - framework/async
type: framework
last_updated: 2026-12-12
status: complete
---
# Promise Library
> evaera's Promise library brings JavaScript-style promises to Luau, with chaining, cancellation, retry and combinators for orchestrating asynchronous work.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Roblox yields implicitly: many APIs block the calling thread. [[Coroutines]] and the [[Task_Library]] handle that well for simple flows, but composing many async operations (parallel fetches, timeouts, retry with backoff, cancellation on player leave) gets verbose. Promise models an operation as a value with states (started, resolved, rejected, cancelled) and chainable handlers. It was core to [[Knit]]'s startup and is installable via [[Wally]].

## How it works
- `Promise.new(function(resolve, reject, onCancel) ... end)` runs the executor on a new thread.
- `:andThen(onResolve, onReject)` and `:catch(fn)` chain; `:finally(fn)` always runs. Errors thrown in handlers become rejections, with a traceback.
- `:await()` yields and returns `(ok, value)`; `:expect()` yields and throws on rejection. Prefer chaining at boundaries and await within linear code.
- **Cancellation**: `promise:cancel()` runs `onCancel` hooks and cancels the upstream chain if no other consumer needs it, which is useful for [[Instance_Lifecycle_and_Destroy]] cleanup (cancel when a player leaves).
- Combinators: `Promise.all`, `Promise.race`, `Promise.some`, `Promise.allSettled`, `Promise.delay`, `Promise.try`, `Promise.fromEvent`, and `Promise.retry(callback, times, ...)`.
- Unhandled rejections are warned about, so errors are not silently swallowed (compare [[Error_Handling_pcall_xpcall]]).

## Example
```lua
local Promise = require(game.ReplicatedStorage.Packages.Promise)
local DataStoreService = game:GetService("DataStoreService")

local store = DataStoreService:GetDataStore("Example")

local function loadCoins(userId: number)
	return Promise.retry(function()
		return Promise.new(function(resolve, reject)
			local ok, result = pcall(store.GetAsync, store, tostring(userId))
			if ok then resolve(result or 0) else reject(result) end
		end)
	end, 3):timeout(10)
end

loadCoins(1234)
	:andThen(function(coins)
		print("coins", coins)
	end)
	:catch(function(err)
		warn("load failed:", err)
	end)
```

## Gotchas and best practices
- Yielding inside `andThen` handlers is fine, but forgetting to `return` the inner promise breaks chaining.
- Always attach `:catch` or use `:await` and check, or you get unhandled-rejection warnings.
- Native alternatives exist: plain `task.spawn` plus `pcall` for fire-and-forget, `BindableEvent`-style waits via [[Signal_Libraries]]. Use Promise where cancellation or combinators earn their keep.
- Remember to `:cancel()` pending promises on teardown; combine with [[Cleanup_Libraries]] (`Janitor:AddPromise`, `Trove:AddPromise`).
- Performance: each Promise allocates; avoid in per-frame hot paths ([[Frame_Budgeting]]).
- Retries on DataStore calls must respect request budgets ([[DataStoreService]]).

## Related
- [[Coroutines]] — the primitive underneath.
- [[Task_Library]] — simpler scheduling alternative.
- [[Cleanup_Libraries]] — cancelling promises on teardown.
- [[Knit]] — a framework that used Promise for startup.
- [[Error_Handling_pcall_xpcall]] — baseline error handling.
