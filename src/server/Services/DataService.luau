--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.
-- In-memory only: nothing is persisted yet.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local ProfileTemplate = require(Shared.Progression.ProfileTemplate)
local Types = require(Shared.Types)

export type Profile = ProfileTemplate.Profile

local DataService = {
	Priority = 10,
	ProfileLoaded = Signal.new() :: Signal.Signal<Player, Profile>,
	ProfileReleasing = Signal.new() :: Signal.Signal<Player, Profile>,
}

local profiles: { [Player]: Profile } = {}
local dirty: { [Player]: boolean } = {}

local function toPublic(profile: Profile): Types.PublicProfile
	return {
		xp = profile.xp,
		rank = 1,
		rankTitle = "Cadet",
		xpIntoRank = profile.xp,
		xpForNextRank = 1000,
		credits = profile.credits,
		prestige = profile.prestige,
		conduct = profile.conduct,
		vehicles = profile.vehicles,
		activeVehicle = profile.activeVehicle,
		items = profile.items,
		passes = {},
		settings = profile.settings,
		stats = profile.stats,
		achievements = profile.achievements,
		daily = profile.daily,
		tutorial = profile.tutorial,
		garageSlots = 4,
	}
end

-- The loaded profile, or nil while loading. Treat as read-only; mutate through update().
function DataService.getProfile(player: Player): Profile?
	return profiles[player]
end

-- Yields until the profile is loaded or the timeout (default 20 s) passes.
function DataService.waitForProfile(player: Player, timeout: number?): Profile?
	local deadline = os.clock() + (timeout or 20)
	while not profiles[player] and player.Parent ~= nil and os.clock() < deadline do
		task.wait(0.1)
	end
	return profiles[player]
end

-- Applies a mutation and schedules a ProfileSync to the owner. False when no profile is loaded.
function DataService.update(player: Player, mutate: (profile: Profile) -> ()): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	mutate(profile)
	dirty[player] = true
	return true
end

-- Sends ProfileSync to every player whose profile changed. Driven from Heartbeat (≤ 4 Hz).
function DataService.flush()
	for player in dirty do
		local profile = profiles[player]
		if profile then
			Net.send(player, "ProfileSync", toPublic(profile))
		end
	end
	table.clear(dirty)
end

local function onPlayerAdded(player: Player)
	local profile = ProfileTemplate.new()
	profile.createdAt = workspace:GetServerTimeNow()
	profile.lastSeenAt = profile.createdAt
	profiles[player] = profile
	DataService.ProfileLoaded:Fire(player, profile)
end

function DataService.Init(_self: any)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		local profile = profiles[player]
		if profile then
			DataService.ProfileReleasing:Fire(player, profile)
		end
		profiles[player] = nil
		dirty[player] = nil
	end)
	Net.on("ClientReady", function(player: Player)
		dirty[player] = true
	end)
end

function DataService.Start(_self: any)
	for _, player in Players:GetPlayers() do
		if not profiles[player] then
			onPlayerAdded(player)
		end
	end
	local accumulator = 0
	game:GetService("RunService").Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= 0.25 then
			accumulator = 0
			DataService.flush()
		end
	end)
end

return DataService
