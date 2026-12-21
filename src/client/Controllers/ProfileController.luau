--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)

local ProfileController = {
	Priority = 10,
	Changed = Signal.new() :: Signal.Signal<Types.PublicProfile>,
}

local current: Types.PublicProfile? = nil

function ProfileController.get(): Types.PublicProfile?
	return current
end

function ProfileController.getSetting(key: string): any
	local profile = current
	if not profile then
		return nil
	end
	return (profile.settings :: any)[key]
end

-- Optimistic local update, then tells the server.
function ProfileController.setSetting(key: string, value: any)
	local profile = current
	if profile then
		(profile.settings :: any)[key] = value
		ProfileController.Changed:Fire(profile)
	end
	Net.fire("UpdateSettings", { [key] = value })
end

function ProfileController.Init(_self: any)
	Net.on("ProfileSync", function(profile: Types.PublicProfile)
		current = profile
		ProfileController.Changed:Fire(profile)
	end)
end

return ProfileController
