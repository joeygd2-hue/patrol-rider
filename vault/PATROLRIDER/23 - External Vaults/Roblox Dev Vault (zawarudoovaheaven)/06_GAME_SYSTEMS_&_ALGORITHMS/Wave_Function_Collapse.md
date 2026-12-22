---
aliases: [Wave Function Collapse, WFC, Tile Constraint Solver]
tags:
  - roblox-dev
  - systems/procgen
type: code-pattern
last_updated: 2026-12-12
status: complete
---
# Wave Function Collapse
> Wave Function Collapse fills a grid by repeatedly collapsing the most constrained cell to one tile and propagating adjacency rules, producing locally consistent maps from a small tile set.

Up: [[MOC_Game_Systems]]

## Overview
WFC is a constraint solver rather than physics. Every cell starts as a superposition: the set of all tiles that could go there. You define which tiles may sit next to which in each direction (hand-authored, or inferred from an example). The algorithm then picks a cell, fixes it to one tile, removes now-impossible options from its neighbours, and repeats. It suits modular building kits, dungeons, towns, and road networks where [[Noise_Functions]] alone cannot guarantee valid joins.

## How it works
1. **Tiles and sockets.** Give each tile a socket label per side (`"road"`, `"grass"`, `"wall"`). Two tiles may be adjacent if the facing sockets match. Include rotated variants as separate tiles, with weights to bias frequency.
2. **Initialize** every cell with all tiles.
3. **Observe.** Choose the cell with the lowest entropy (fewest options, break ties with randomness) and collapse to one tile, picked by weight from a seeded `Random` so results are reproducible ([[Procedural_Generation]]).
4. **Propagate.** Use a queue: when a cell loses options, re-check each neighbour and remove tiles with no compatible partner, enqueueing any neighbour that changed.
5. **Contradiction.** If a cell reaches zero options, backtrack (a snapshot stack) or restart with a new sub-seed. Restart is simpler and usually fine for small grids.
6. **Realize.** Clone prefab models into positions ([[Storage_Containers]]).

## Example
```lua
-- tiles[name] = { sockets = { north, east, south, west }, weight = n }
local function compatible(a: any, b: any, dir: number): boolean
	return a.sockets[dir] == b.sockets[(dir + 1) % 4 + 1] -- opposite side
end

local function propagate(grid, queue, tiles)
	while #queue > 0 do
		local cell = table.remove(queue)
		for dir, neighbour in cell.neighbours do
			local changed = false
			for name in neighbour.options do
				local ok = false
				for other in cell.options do
					if compatible(tiles[other], tiles[name], dir) then ok = true break end
				end
				if not ok then neighbour.options[name] = nil; changed = true end
			end
			if changed then table.insert(queue, neighbour) end
		end
	end
end
```
Direction indices run 1..4 as north, east, south, west, so the opposite of `dir` is `(dir + 1) % 4 + 1`.

## Gotchas and best practices
- Generate in chunks and pin border cells to keep neighbouring chunks consistent; infinite WFC is hard.
- Time-slice the solver ([[Frame_Budgeting]]); large grids stall a frame otherwise.
- Pin required tiles (spawn, exit) first, then verify connectivity ([[PathfindingService]]).
- Keep tile counts small; options and rules grow quickly.
- Pre-validate the ruleset offline so contradictions are rare.

## Related
- [[Procedural_Generation]] — seeded determinism
- [[Noise_Functions]] — alternative terrain method
- [[Frame_Budgeting]] — time-slicing the solver
- [[Storage_Containers]] — prefab storage
- [[PathfindingService]] — connectivity checks
- [[Table_Library_and_Freezing]] — freezing tile definitions
- [[Bitwise_Operators]] — store each cell's remaining options as a bitmask for fast intersection
- [[Luau_Micro_Optimizations]] — keep the propagation loop allocation-free
