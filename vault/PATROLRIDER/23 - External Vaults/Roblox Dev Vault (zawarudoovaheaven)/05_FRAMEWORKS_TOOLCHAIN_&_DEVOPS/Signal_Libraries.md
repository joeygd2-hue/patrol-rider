---
aliases: [GoodSignal, LemonSignal, Signal libraries, pure Luau signals]
tags:
  - roblox-dev
  - framework/events
type: framework
last_updated: 2026-12-12
status: complete
---
# Signal Libraries
> Pure-Luau signal classes such as GoodSignal and LemonSignal replace BindableEvent for in-script events, avoiding its overhead and argument copying.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
A `BindableEvent` is an Instance: firing it copies table arguments, defers according to `SignalBehavior` ([[Signals_and_Events]]), and costs more than a function call. For module-to-module events inside one environment, a plain-Luau signal that stores connected callbacks and calls them directly is faster and passes tables by reference. **GoodSignal** (by stravant) popularised the design: connections form a linked list, and firing reuses a free thread to run handlers, so handlers may yield without blocking the firer and without allocating per call. **LemonSignal** is a similar library emphasising speed and a familiar API; benchmark claims vary, so measure yourself ([[Benchmarking_Methodology]]).

## How it works
- API mirrors `RBXScriptSignal`: `:Connect(fn)`, `:Once(fn)`, `:Wait()`, `:Fire(...)`, `:DisconnectAll()`, `:Destroy()`.
- Connections return an object with `:Disconnect()` and a `Connected` flag, so existing cleanup code ([[Cleanup_Libraries]]) accepts them.
- Firing runs handlers synchronously on the firer's stack in reverse-registration or list order depending on the library, spawning a thread per handler only when needed.
- A signal made this way is **not replicated** and cannot cross the client/server boundary; use [[RemoteEvents]] for that.
- Available through [[Wally]] (several implementations exist, including sleitnick's Signal) or vendored.

## Example
```lua
--!strict
local Signal = require(game.ReplicatedStorage.Packages.Signal)

local CoinService = {}
CoinService.CoinsChanged = Signal.new()

local coins: { [Player]: number } = {}

function CoinService.add(player: Player, amount: number)
	local new = (coins[player] or 0) + amount
	coins[player] = new
	CoinService.CoinsChanged:Fire(player, new)
end

local connection = CoinService.CoinsChanged:Connect(function(player, total)
	print(player.Name, "now has", total)
end)

CoinService.add(game.Players.LocalPlayer, 5)
connection:Disconnect()
```

## Gotchas and best practices
- Handlers run synchronously: an error in one handler is reported but should not break the firer; a handler that yields does not block others in good implementations. Verify the behaviour of your chosen library.
- Disconnect on teardown. Leaked connections keep closures alive and are a classic cause of [[Memory_Leaks]].
- Passing tables by reference means handlers can mutate shared state; freeze or copy where it matters ([[Table_Library_and_Freezing]]).
- Native `BindableEvent` still makes sense when you need Instance-based events visible in Studio or cross-script wiring without requires.
- Avoid signals for per-frame data flow; direct function calls are cheaper ([[Frame_Budgeting]]).
- Document the signature types ([[Luau_Type_System]]) since signals are untyped by default.

## Related
- [[Signals_and_Events]] — engine signals this mimics.
- [[Cleanup_Libraries]] — manage connection lifetimes.
- [[Memory_Leaks]] — what leaked connections cause.
- [[RemoteEvents]] — the cross-boundary counterpart.
- [[Promise_Library]] — `Promise.fromEvent` bridges signals to promises.
