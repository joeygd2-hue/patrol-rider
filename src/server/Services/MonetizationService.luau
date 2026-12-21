--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local MonetizationService = {}

-- Whether the player owns the game pass registered under this key in Config/Monetization.
function MonetizationService.hasPass(_player: Player, _passKey: string): boolean
	return false
end

return MonetizationService
