---
aliases: [Finite State Machine, FSM, State Machines]
tags:
  - roblox-dev
  - systems/ai
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Finite State Machines
> A finite state machine holds exactly one active state at a time and moves between states through explicit transitions, which keeps NPC, player-action, and round logic predictable.

Up: [[MOC_Game_Systems]]

## Overview
FSMs fit anything with a small set of mutually exclusive modes: NPC `Idle -> Chase -> Attack -> Flee`, player action states `Idle / Attacking / Stunned / Dead`, or a round `Intermission -> Playing -> Ending` ([[Round_and_Match_Systems]]). They replace tangled boolean flags (`isAttacking and not isStunned and ...`) with one variable that cannot be in two modes at once. Past a certain size they explode in transitions; then move to [[Behavior_Trees]] or [[Utility_AI]].

## How it works
- Each state defines `enter`, `update(dt)`, and `exit` callbacks, plus a function that returns the next state name or nil.
- A `transition(to)` call runs `exit` on the old state, swaps, then runs `enter` on the new one. Guard against re-entrant transitions by queueing a pending state when a transition is requested inside a callback.
- Drive `update` from a single loop on `RunService.Heartbeat` for all machines ([[RunService_and_Frame_Events]]), not a thread per NPC; throttle low-priority NPCs ([[Frame_Budgeting]]).
- Use a transition table of allowed edges so illegal jumps (Dead to Attack) are impossible by construction.

## Example
```lua
type State = { enter: ((any) -> ())?, update: ((any, number) -> string?)?, exit: ((any) -> ())? }

local FSM = {}
FSM.__index = FSM

function FSM.new(owner: any, states: { [string]: State }, initial: string)
	local self = setmetatable({ owner = owner, states = states, current = "" }, FSM)
	self:transition(initial)
	return self
end

function FSM:transition(name: string)
	local old = self.states[self.current]
	if old and old.exit then old.exit(self.owner) end
	self.current = name
	local new = self.states[name]
	if new.enter then new.enter(self.owner) end
end

function FSM:update(dt: number)
	local s = self.states[self.current]
	local nextName = s.update and s.update(self.owner, dt)
	if nextName and nextName ~= self.current then self:transition(nextName) end
end
```
See [[OOP_with_Metatables]] for the class pattern used above.

## Gotchas and best practices
- Disconnect events and cancel tasks in `exit`, or old states keep acting after you leave them ([[Cleanup_Libraries]]).
- Use timestamps (`os.clock`) rather than `task.wait` inside states; waiting inside `update` blocks the loop.
- Hierarchical states (a shared "Combat" parent) avoid duplicating transitions, such as "any state can go to Dead".
- Server owns the machine; clients receive the state name via [[Attributes]] to drive animation ([[Animation_System]]).
- Name states as enums or string constants and type them ([[Luau_Type_System]]).
- Combine with [[PathfindingService]] inside Chase or Patrol states.

## Related
- [[Behavior_Trees]] — scales better as behaviors grow
- [[Utility_AI]] — scored alternative to fixed transitions
- [[Round_and_Match_Systems]] — round loop as an FSM
- [[OOP_with_Metatables]] — class pattern
- [[RunService_and_Frame_Events]] — single update loop
- [[Animation_System]] — states drive animations
