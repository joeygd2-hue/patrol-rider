---
aliases: [Type Narrowing, Type Guards, Type Casts]
tags:
  - roblox-dev
  - luau/type-system
type: concept
last_updated: 2026-12-12
status: complete
---
# Type Refinement
> Refinement narrows a value's static type inside a branch using `type`/`typeof` checks, truthiness, equality and `IsA`, while `::` assertions override the checker when you know better.

Up: [[MOC_Luau_Core]]

## Overview
Under `--!strict` ([[Type_Checking_Modes]]) you cannot use an `unknown` or union value until it is narrowed. The checker follows control flow: after a guard, the variable has a narrower type within the guarded block and often after an early `return`. Mastering refinement is how you work with `Instance?` results, remote arguments and tagged unions without `any`.

## How it works
Recognized refinements:
- Truthiness: `if x then` removes `nil` (and `false`).
- Equality: `if x == nil`, `x == "idle"` narrows to literal types.
- `type(x) == "number"` and `typeof(x) == "Vector3"` narrow primitives and Roblox datatypes.
- `x:IsA("BasePart")` refines `Instance` to a class type (works on method-call form).
- Discriminated unions: give each variant a literal tag field and test it: `if msg.kind == "damage" then`.
- Assertions: `assert(x)` and `if not x then return end` narrow afterwards.
- Casts: `expr :: T` forces a type; it errors only if the types are completely unrelated. It is erased at runtime.
- `unknown` cannot be cast silently from `any`-less code, so refine first.

## Example
```lua
--!strict
type Hit = { kind: "hit", damage: number }
type Heal = { kind: "heal", amount: number }
type Msg = Hit | Heal

local function apply(hp: number, m: Msg): number
	if m.kind == "hit" then
		return hp - m.damage
	else
		return hp + m.amount
	end
end

local function handle(arg: unknown)
	if typeof(arg) ~= "Instance" or not arg:IsA("BasePart") then
		return
	end
	arg.Anchored = true -- arg: BasePart
end
```

## Gotchas and best practices
- Refinement is lost across function calls and after mutation: store to a local first, because fields may change in a call.
- `typeof(x) == "table"` narrows to `table` but not to your record type; use a discriminant field or a validator ([[Server_Validation]]).
- Overusing `:: any` or `:: T` hides bugs; reserve casts for engine APIs such as `FindFirstChild("Head") :: Part`, ideally after a runtime check ([[Instance_Class]]).
- Remote arguments are `any` at the boundary; validate and refine before use ([[RemoteEvents]]).
- Refinements on `self.field` can be fragile; copy to a local.
- Behavior differs slightly between the old and new solver; test in both when authoring libraries.

## Related
- [[Luau_Type_System]] — the types being narrowed
- [[Generics_and_Type_Functions]] — refining generic values
- [[Error_Handling_pcall_xpcall]] — `assert` as a narrowing tool
- [[Server_Validation]] — runtime counterpart to static refinement
- [[DataModel_Hierarchy]] — why `Instance?` shows up everywhere
