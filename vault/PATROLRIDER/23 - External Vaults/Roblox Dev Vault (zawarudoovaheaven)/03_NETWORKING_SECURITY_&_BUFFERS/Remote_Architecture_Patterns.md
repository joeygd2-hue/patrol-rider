---
aliases: [Remote Patterns, Remote Multiplexing, Typed Remote Wrappers]
tags:
  - roblox-dev
  - networking/architecture
type: architecture
last_updated: 2026-12-12
status: complete
---
# Remote Architecture Patterns
> Structured ways to organize many remotes: a single multiplexed channel, typed wrappers, request/response with ids, and middleware.

Up: [[MOC_Networking_Security]]

## Overview
Past a dozen remotes, raw `RemoteEvent` instances turn into an undocumented, unvalidated API surface. Architecture patterns put a thin layer between the engine remote and your game code so validation, rate limiting and logging happen in one place. This is the layer that libraries in [[Networking_Libraries]] and IDLs in [[Zap_and_Blink_IDL]] automate. It supports [[Server_Validation]] and [[Rate_Limiting]] without repeating them in every handler.

## How it works
- **Named registry:** a ModuleScript defines each endpoint (name, argument schema, handler, cooldown). The server creates the [[RemoteEvents]] from that registry, and the client gets a typed `Net.Attack(...)` function.
- **Single-remote multiplexing:** one RemoteEvent carries `(opcode, payload)`. Fewer instances, easy central middleware; the cost is that your own dispatch must be as robust as the engine's.
- **Request/response over events:** the client sends `(requestId, args)`, the server replies `(requestId, ok, data)`, and a timeout resolves stale ids. This avoids the hazards in [[RemoteFunctions]] and fits [[Promise_Library]].
- **Middleware chain:** each message passes `rateLimit -> validate -> authorize -> handler`. Failures route to one logger feeding [[Anti_Cheat_Architecture]].
- **Typed wrappers:** Luau type annotations ([[Luau_Type_System]]) on the module's public functions give autocomplete; the schema is also the runtime check.

## Example
```lua
--!strict
local Net = {}
type Schema = { [number]: string } -- typeof names per argument

function Net.bind(remote: RemoteEvent, schema: Schema, handler: (Player, ...any) -> ())
	remote.OnServerEvent:Connect(function(player: Player, ...: any)
		local args = table.pack(...)
		if args.n ~= #schema then return end
		for i, expected in schema do
			if typeof(args[i]) ~= expected then return end
		end
		handler(player, ...)
	end)
end

return Net
```

## Gotchas and best practices
- Centralize validation; one forgotten handler is the one exploiters find.
- Keep opcodes versioned if client and server can differ during rolling updates.
- Multiplexing hides traffic in the Network stats per-remote view; add your own counters.
- Generated code from an IDL beats hand-written schemas for drift; hand-rolled is fine for small games.
- Do not leak server-only info through error replies.
- Avoid putting giant tables in one message; see [[Network_Bandwidth_Budget]].

## Related
- [[Networking_Libraries]] — existing implementations
- [[Zap_and_Blink_IDL]] — generated typed remotes
- [[Server_Validation]] — schema checks
- [[Rate_Limiting]] — middleware stage
- [[RemoteFunctions]] — what request/response replaces
- [[Promise_Library]] — async wrappers
- [[Luau_Type_System]] — typing the wrappers
- [[ModuleScripts_and_require]] — registry module layout
