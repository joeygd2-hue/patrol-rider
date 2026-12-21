--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local Signal = require(Shared.Core.Signal)
local PlanTypes = require(Shared.World.PlanTypes)
local WorldData = require(Shared.World.WorldData)

local log = Log.scope("World")

local WorldService = {
	Priority = 20,
	Ready = Signal.new() :: Signal.Signal<>,
}

local ready = false

function WorldService.isReady(): boolean
	return ready
end

-- Spawn point by id; the headquarters (first) spawn when id is nil/unknown.
function WorldService.getSpawn(id: string?): PlanTypes.SpawnPoint
	local spawns = WorldData.get().plan.spawns
	if id then
		for _, spawn in spawns do
			if spawn.id == id then
				return spawn
			end
		end
	end
	return spawns[1]
end

function WorldService.getSpawns(): { PlanTypes.SpawnPoint }
	return WorldData.get().plan.spawns
end

-- Server-driven time of day, 0..24.
function WorldService.getClockTime(): number
	return 21
end

function WorldService.Init(_self: any)
	local world = Instance.new("Folder")
	world.Name = GameConfig.Folders.World
	local plan = WorldData.get().plan
	local size = plan.max - plan.min
	local ground = Instance.new("Part")
	ground.Name = "Ground"
	ground.Anchored = true
	ground.Size = Vector3.new(size.X, 4, size.Z)
	ground.CFrame = CFrame.new((plan.min.X + plan.max.X) / 2, -1.5, (plan.min.Z + plan.max.Z) / 2)
	ground.Material = Enum.Material.Asphalt
	ground.Color = Color3.fromRGB(52, 54, 58)
	ground.Parent = world
	world.Parent = workspace

	for _, name in { GameConfig.Folders.Vehicles } do
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = workspace
	end
end

function WorldService.Start(_self: any)
	ready = true
	WorldService.Ready:Fire()
	log.info("stub world ready")
end

return WorldService
