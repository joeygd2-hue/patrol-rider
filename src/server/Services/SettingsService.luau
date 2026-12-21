--!strict
--[[
	SettingsService — validates and stores player settings (UpdateSettings).

	The client applies a change optimistically (ProfileController.setSetting)
	and sends a partial patch. Every key is validated on its own against
	Progression/SettingsSchema: unknown keys and unusable values are dropped,
	numbers are clamped and rounded. The profile is then marked dirty either
	way, so the next ProfileSync (≤ 4 Hz) carries the authoritative values and
	corrects any optimistic value the server did not accept.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local SettingsSchema = require(Shared.Progression.SettingsSchema)
local DataService = require(script.Parent.DataService)

local SettingsService = {
	-- (player, changedKeys) after a patch changed at least one value.
	Changed = Signal.new() :: Signal.Signal<Player, { string }>,
}

-- Applies an untrusted patch ({ key = value }) to the player's settings.
-- Returns the keys whose stored value changed (sorted). Does not yield.
function SettingsService.apply(player: Player, patch: any): { string }
	local changed: { string } = {}
	DataService.update(player, function(profile)
		changed = SettingsSchema.applyPatch(profile.settings, patch)
	end)
	if #changed > 0 then
		SettingsService.Changed:Fire(player, changed)
	end
	return changed
end

-- One stored setting of a player (nil while the profile is loading).
function SettingsService.get(player: Player, key: string): any
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	return (profile.settings :: any)[key]
end

function SettingsService.Init(_self: any)
	Net.on("UpdateSettings", function(player: Player, patch: any)
		SettingsService.apply(player, patch)
	end)
end

return SettingsService
