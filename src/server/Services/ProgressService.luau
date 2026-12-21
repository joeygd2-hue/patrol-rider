--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local DataService = require(script.Parent.DataService)

local ProgressService = {}

-- Single entry point for gameplay events (see docs/ARCHITECTURE.md §6.5 for
-- the event names). Feeds career stats, dailies, achievements, conduct and
-- analytics.
function ProgressService.event(player: Player, name: string, amount: number?, _context: { [string]: any }?)
	DataService.update(player, function(profile)
		profile.stats[name] = (profile.stats[name] or 0) + (amount or 1)
	end)
end

return ProgressService
