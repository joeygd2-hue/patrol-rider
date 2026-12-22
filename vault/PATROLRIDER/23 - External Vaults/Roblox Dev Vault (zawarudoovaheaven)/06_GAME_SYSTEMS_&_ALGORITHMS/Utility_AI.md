---
aliases: [Utility AI, Scored Action Selection, Considerations]
tags:
  - roblox-dev
  - systems/ai
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Utility AI
> Utility AI scores every available action from the current world state and runs the highest scorer, giving NPCs fluid, context-sensitive decisions without hand-wired transitions.

Up: [[MOC_Game_Systems]]

## Overview
Instead of "if low health then flee", each action has a set of **considerations**: inputs normalized to 0..1 (health fraction, distance to target, ammo, fear) passed through **response curves** and multiplied or averaged into one score. The NPC periodically re-evaluates and picks the best action. Behavior emerges from tuning curves, which suits survival NPCs, shopkeepers, and companions where many soft factors compete.

## How it works
- Normalize inputs: `t = math.clamp((value - min) / (max - min), 0, 1)`.
- Apply a curve: linear `t`, quadratic `t^2` (cares little until high), inverse `1 - t`, or logistic for a sharp threshold.
- Combine considerations by multiplication (any zero vetoes the action) or by weighted average; multiply by a per-action weight for personality.
- Compensate for multiplying many factors: raise the product to `1 / n` or apply the "modification factor" trick so actions with more considerations are not unfairly penalized.
- Add **inertia**: give the currently running action a bonus, or a minimum commit time, so the NPC does not flip every tick.
- Re-evaluate on an interval (every 0.25 to 1 s) and stagger NPCs ([[Frame_Budgeting]]).

## Example
```lua
type Consideration = { input: (bb: any) -> number, curve: (number) -> number }
type Action = { name: string, weight: number, considerations: { Consideration }, run: (any) -> () }

local function score(action: Action, bb: any): number
	local s = 1
	for _, c in action.considerations do
		s *= c.curve(math.clamp(c.input(bb), 0, 1))
		if s == 0 then return 0 end
	end
	return s * action.weight
end

local function choose(actions: { Action }, bb: any, current: Action?): Action
	local best, bestScore = actions[1], -1
	for _, a in actions do
		local sc = score(a, bb) + (a == current and 0.1 or 0) -- inertia bonus
		if sc > bestScore then best, bestScore = a, sc end
	end
	return best
end
```

## Gotchas and best practices
- Log scores in a debug overlay; tuning blind is miserable. Visualize with [[BillboardGui_and_SurfaceGui]] during development.
- Keep curves in data tables so designers can tweak without code ([[Table_Library_and_Freezing]] helps freeze shared definitions).
- Hybrid is common: a [[Finite_State_Machines|state machine]] or [[Behavior_Trees|behavior tree]] provides hard structure (stunned, dead), and utility picks among soft choices inside a state.
- Scores must be comparable. Document each consideration's 0..1 meaning.
- Chosen actions still execute through shared systems: [[PathfindingService]] for movement, [[Combat_Framework_Design]] for attacks.
- Randomness: pick weighted-randomly among the top few scores for variety using a seeded `Random` ([[Procedural_Generation]]).

## Related
- [[Behavior_Trees]] — structured alternative
- [[Finite_State_Machines]] — hard-mode layer
- [[Steering_and_Crowds]] — movement output
- [[PathfindingService]] — navigation output
- [[Frame_Budgeting]] — evaluation cadence
- [[Number_Precision_and_Math]] — curve math details
