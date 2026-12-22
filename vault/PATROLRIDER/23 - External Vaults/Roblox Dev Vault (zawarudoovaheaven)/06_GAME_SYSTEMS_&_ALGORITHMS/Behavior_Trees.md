---
aliases: [Behavior Trees, BT, NPC Behavior Tree]
tags:
  - roblox-dev
  - systems/ai
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Behavior Trees
> A behavior tree evaluates a hierarchy of nodes every tick, using selectors, sequences, and decorators to pick NPC actions without the transition spaghetti of large state machines.

Up: [[MOC_Game_Systems]]

## Overview
Every node returns `Success`, `Failure`, or `Running`. The root is ticked from the top; composite nodes decide which child to run. Because priority is expressed by tree order, adding a behavior means inserting a branch, not rewiring transitions as in [[Finite_State_Machines]]. A shared **blackboard** table holds data nodes read and write (target, last-seen position, cooldown deadlines).

## How it works
- **Sequence:** run children in order; stop and return `Failure` on the first failure, `Running` if a child is running, `Success` if all succeed. It reads as "do A then B then C".
- **Selector (fallback):** run children in order; return `Success` on the first success. It reads as "try A, else B, else C", which gives priority.
- **Decorators:** wrap one child: `Inverter`, `Cooldown`, `Repeat`, `Succeeder`, `Condition` (guard).
- **Leaves:** conditions (`HasTarget`, `InRange`) and actions (`MoveTo`, `Attack`, `Wait`). Actions that take time return `Running` and resume next tick; keep leaf state on the blackboard keyed per NPC, not in the shared node.
- Tick at a modest rate (4-10 Hz) per NPC and stagger them ([[Frame_Budgeting]]); behavior does not need 60 Hz.

## Example
```lua
type Status = "Success" | "Failure" | "Running"
type Node = (bb: { [string]: any }) -> Status

local function Sequence(children: { Node }): Node
	return function(bb)
		for _, c in children do
			local s = c(bb)
			if s ~= "Success" then return s end
		end
		return "Success"
	end
end

local function Selector(children: { Node }): Node
	return function(bb)
		for _, c in children do
			local s = c(bb)
			if s ~= "Failure" then return s end
		end
		return "Failure"
	end
end

local hasTarget: Node = function(bb) return bb.target and "Success" or "Failure" end
local attack: Node = function(bb) bb.attack(bb.target); return "Success" end
local patrol: Node = function(bb) bb.patrol(); return "Running" end

local tree = Selector({ Sequence({ hasTarget, attack }), patrol })
```
This simplified version does not remember a `Running` child between ticks; production trees store the running index on the blackboard.

## Gotchas and best practices
- Condition checks every tick are the cost; cache expensive queries like target scans on the blackboard with a refresh interval.
- Keep actions thin: they should call into [[Combat_Framework_Design]] and [[PathfindingService]], not reimplement them.
- Use [[Attributes]] or debug billboards ([[BillboardGui_and_SurfaceGui]]) to display the active node while testing.
- Mix approaches: a [[Utility_AI]] scorer can choose which subtree runs.
- The same engine-neutral idea appears in other discipline guides; the Luau implementation stays small.

## Related
- [[Finite_State_Machines]] — simpler, smaller-scale alternative
- [[Utility_AI]] — scoring-based selection
- [[PathfindingService]] — movement actions
- [[Steering_and_Crowds]] — local movement
- [[Frame_Budgeting]] — tick staggering
- [[Closures_and_Upvalues]] — closure-based node construction
