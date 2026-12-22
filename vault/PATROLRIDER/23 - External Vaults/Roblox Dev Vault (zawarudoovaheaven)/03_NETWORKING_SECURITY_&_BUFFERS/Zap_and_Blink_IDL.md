---
aliases: [Zap, Blink, Networking IDL]
tags:
  - roblox-dev
  - networking/libraries
type: framework
last_updated: 2026-12-12
status: complete
---
# Zap and Blink IDL
> Zap and Blink compile a small schema language into typed Luau networking code that serializes to buffers.

Up: [[MOC_Networking_Security]]

## Overview
Both tools take a declarative file describing events and their data, then generate client and server modules that encode and decode with [[Buffer_Library|buffers]], validate incoming data, and expose typed functions. This gives hand-tuned [[Bitpacking]] and [[Quantization]] without writing them, and consistent validation that supports [[Server_Validation]]. Compare alternatives in [[Networking_Libraries]]. Syntax differs between the two and between versions; check each project's docs before copying.

## How it works
- **Schema:** declare each event with its direction (client to server or server to client), reliability (reliable or unreliable, mapping to [[RemoteEvents]] or [[UnreliableRemoteEvent]]), how handlers are called (single/many, sync/async), and a `data` type: numbers with sized widths (`u8`, `u16`, `f32`...), strings with length limits, arrays and maps with bounds, structs, enums, optionals, Vector3 and Instances.
- **Codegen:** the compiler (installed through a toolchain, see [[Toolchain_Managers]]) writes modules for each side. Re-run it when the schema changes; commit the output or generate it in CI ([[GitHub_Actions_CI_CD]]).
- **Runtime:** generated code writes only the declared bits, rejects out-of-range values, and discards malformed packets.
- **Why smaller:** no per-argument overhead, ranges narrowed to the exact width, booleans packed, optional fields with presence bits.
- **Typing:** generated modules export Luau types, so calls type-check ([[Luau_Type_System]]).

## Example
```lua
-- Schema (illustrative; the exact syntax differs between tools and versions):
--   event Damage = {
--       from: Server, type: Reliable, call: ManyAsync,
--       data: struct { target: u16, amount: u8 }
--   }
-- Luau usage of generated code (names depend on config):
local Net = require(game.ReplicatedStorage.Network.Client)

Net.Damage.On(function(data)
	print(data.target, data.amount)
end)

-- Server side:
-- local Net = require(game.ServerScriptService.Network.Server)
-- Net.Damage.FireAll({ target = 12, amount = 40 })
```

## Gotchas and best practices
- Bound every string, array and map in the schema; unbounded fields are an attack surface.
- Regenerate on both sides in the same release; wire formats are not backward compatible.
- Generated validation checks shapes; authorization and semantic checks remain yours ([[Server_Authority]]).
- Instances in schemas still become nil if the receiver cannot see them; treat as optional.
- Keep the schema file the single source of truth, version-controlled with [[Rojo]] projects.
- Check each tool's current options and maintenance status before adopting.

## Related
- [[Networking_Libraries]] — comparison
- [[Bitpacking]] — what is generated
- [[Quantization]] — sized numeric types
- [[Buffer_Library]] — serialization target
- [[Server_Validation]] — validation still needed
- [[Rojo]] — project integration
- [[GitHub_Actions_CI_CD]] — generate in CI
- [[Toolchain_Managers]] — installing
- [[Custom_Serialization]] — manual equivalent
