---
aliases: [Remote Argument Validation, Input Sanitization]
tags:
  - roblox-dev
  - security/validation
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Server Validation
> Validate every remote argument on the server: type, shape, range, finiteness, and relationship to server state.

Up: [[MOC_Networking_Security]]

## Overview
Each `OnServerEvent` or `OnServerInvoke` handler ([[RemoteEvents]], [[RemoteFunctions]]) receives attacker-controlled data. Validation is the first gate; authorization and rate checks follow ([[Rate_Limiting]], [[Server_Authority]]). Do it uniformly, ideally in one wrapper ([[Remote_Architecture_Patterns]]).

## Pattern
- **Argument count and types:** check `typeof(x)` for each argument. A missing argument is `nil`; extras arrive too.
- **Numbers:** reject NaN (`x ~= x`) and infinities (`math.abs(x) == math.huge`); then range-check; integers need `x % 1 == 0`. NaN slips past comparisons like `x < max` because they are false.
- **Strings:** cap length, restrict to expected set (an enum table lookup), and filter user text via [[Text_Filtering_TextService]] before showing it to others.
- **Tables:** verify it is an array or dictionary as expected, bound its size, and check each element; never iterate unbounded client tables.
- **Instances:** check `typeof(inst) == "Instance"`, `inst:IsA(...)`, that it is a descendant of an allowed container, and that the player may act on it (ownership, distance). Prefer ids over Instances.
- **Vectors/CFrames:** components finite, magnitude bounded, unit vectors near length 1.
- **Semantic checks:** does it make sense now? Cooldown, distance ([[Movement_Sanity_Checks]]), stock, state machine step.
- Reject silently or log; do not echo detailed errors to clients.

## Example
```lua
--!strict
local function isFinite(n: unknown): boolean
	return typeof(n) == "number" and n == n and math.abs(n) ~= math.huge
end

local function validateAim(player: Player, dir: unknown, slot: unknown): (Vector3?, number?)
	if typeof(dir) ~= "Vector3" or not isFinite(dir.X) or not isFinite(dir.Y) or not isFinite(dir.Z) then
		return nil
	end
	if math.abs(dir.Magnitude - 1) > 0.01 then return nil end
	if typeof(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > 4 then return nil end
	return dir, slot
end
```

## Gotchas and best practices
- Validate before any yielding call; state can change across a yield.
- `typeof` is more reliable than `type` for Roblox datatypes.
- Clamp-and-continue hides attacks; reject-and-log reveals them.
- Never use `loadstring` or `require` on client-provided data.
- Use the Luau type system for documentation only; types vanish at runtime ([[Luau_Type_System]]).
- Re-validate when state is read back from [[DataStoreService]] too; stored data can be corrupted by past bugs.

## Related
- [[Server_Authority]] — the principle
- [[Rate_Limiting]] — next gate
- [[Exploit_Taxonomy]] — argument injection class
- [[Remote_Architecture_Patterns]] — central wrapper
- [[Movement_Sanity_Checks]] — position claims
- [[Text_Filtering_TextService]] — user text
- [[Luau_Type_System]] — static checks vs runtime
- [[DataStoreService]] — re-validate loaded data
