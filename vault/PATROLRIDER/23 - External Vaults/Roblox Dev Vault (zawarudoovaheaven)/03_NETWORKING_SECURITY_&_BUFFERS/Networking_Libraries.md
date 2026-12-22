---
aliases: [Networking Libs, ByteNet vs Zap vs Blink]
tags:
  - roblox-dev
  - networking/libraries
type: framework
last_updated: 2026-12-12
status: complete
---
# Networking Libraries
> A comparison of community networking libraries that wrap remotes with typed, validated, buffer-based messaging.

Up: [[MOC_Networking_Security]]

## Overview
Hand-rolling [[Remote_Architecture_Patterns]], [[Custom_Serialization]] and validation is work, so the community built libraries that do it. Most modern ones serialize to [[Buffer_Library|buffers]] and validate on receive. Library versions, maintenance state and exact features change; verify each project's repository and docs before adopting. See also [[Community_Modules_Index]].

## How it works
- **Zap and Blink (IDL + codegen):** you declare events in a schema file and a compiler emits Luau for both sides. Strong typing, small packets, validation generated from the schema, no runtime interpretation cost. See [[Zap_and_Blink_IDL]]. Needs a build step (the toolchain via [[Rojo]] and [[Toolchain_Managers]]).
- **ByteNet (runtime schemas):** define types and packets in Luau at runtime; no separate compiler. Simple to adopt; some runtime serialization overhead compared with generated code.
- **BridgeNet2:** batching and a friendly API with serialization and rate limiting; widely used but older; check its maintenance state.
- **Red:** an ergonomic remote/event layer with middleware-like features (limits, validation); fewer bit-level optimizations.
- **Warp:** a performance-oriented library with buffer serialization and built-in rate limiting; check current docs for features.
- **Roblox remotes directly:** fine for small games; add your own validation ([[Server_Validation]]) and [[Rate_Limiting]].

How to choose: need max compression and static types, use an IDL tool; prefer no build step, use a runtime schema library; tiny project, raw remotes plus a wrapper. Also check Luau typing support, [[UnreliableRemoteEvent]] support, and whether it exposes per-remote stats ([[Network_Bandwidth_Budget]]).

## Example
```lua
-- Typical shape of any typed networking library (pseudo-API; names differ per library)
local Net = require(game.ReplicatedStorage.Net) -- generated or library module

-- Server
Net.Attack.On(function(player: Player, targetId: number)
	-- schema validation already ran; still apply game-rule checks
end)

-- Client
Net.Attack.Fire(42)
```

## Gotchas and best practices
- Libraries validate shapes, not game rules; keep authorization checks in your handlers.
- Pin versions; a library update changes the wire format, so client and server must ship together.
- Prefer actively maintained projects; archived ones become liabilities.
- Measure before switching; remotes are rarely the bottleneck compared with replicated properties ([[Network_Performance]]).
- Evaluate debuggability: logs, stats, and error messages for malformed packets.
- Do not mix several libraries on the same event surface.

## Related
- [[Zap_and_Blink_IDL]] — codegen details
- [[Remote_Architecture_Patterns]] — DIY alternative
- [[Custom_Serialization]] — what they automate
- [[Community_Modules_Index]] — other modules
- [[Rojo]] — build integration
- [[Toolchain_Managers]] — installing compilers
- [[Network_Performance]] — measure first
- [[Server_Validation]] — still needed
