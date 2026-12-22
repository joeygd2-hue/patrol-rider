--!strict
--[[
	HighwayService — the highway run: while a player is on patrol, passing
	traffic fast and close scores points, builds a combo and pays when the run
	is over (Config/HighwayConfig, Highway/HighwayRun).

	The server decides everything: it measures passes itself from its own
	traffic positions and the vehicle poses it accepted (PursuitPasses, the
	same detector pursuits use). The client only reports hits, and those can
	only end a run.

	No run is counted in a pursuit (its passes pay by themselves), in an
	activity from the mode menu, in the guided first shift, in the garage bay or without a car. A run
	that is on when one of these starts is paid like one that ended well.

	Sends HighwayRun (state, 4 x a second while a run is on), HighwayPass and
	HighwayEnd. Boards: "highway" (points of one run), "highway_combo".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local HighwayConfig = require(Shared.Config.HighwayConfig)
local HighwayRun = require(Shared.Highway.HighwayRun)
local Net = require(Shared.Core.Net)
local PursuitPasses = require(Shared.Pursuit.PursuitPasses)
local ActivityService = require(script.Parent.ActivityService)
local EconomyService = require(script.Parent.EconomyService)
local IncidentService = require(script.Parent.IncidentService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ProgressService = require(script.Parent.ProgressService)
local TrafficService = require(script.Parent.TrafficService)
local TutorialService = require(script.Parent.TutorialService)
local VehicleService = require(script.Parent.VehicleService)

local HighwayService = { Priority = 110 }

type Entry = { run: HighwayRun.Run, sentAt: number }

local entries: { [Player]: Entry } = {}
local tracker = PursuitPasses.new(HighwayConfig.Pass)
local clock = 0
local accumulator = 0

local function code3(player: Player): boolean
	return VehicleService.getEmergency(player) >= GameConfig.LightStage.Code3
end

local function counts(player: Player): boolean
	if
		VehicleService.isHeld(player)
		or ActivityService.isActive(player)
		or TutorialService.getMachine(player) ~= nil
	then
		return false
	end
	local incident = IncidentService.getActiveFor(player)
	return incident == nil or (incident.phase ~= "Pursuit" and incident.phase ~= "Escalated")
end

-- Ends the player's run and pays it. `crashed`: a hit ended it.
function HighwayService.finish(player: Player, crashed: boolean)
	local entry = entries[player]
	if not entry then
		return
	end
	tracker:cancel(player.UserId)
	local run = entry.run
	local points, passes = run.points, run.passes
	HighwayRun.reset(run)
	if passes == 0 then
		return
	end
	local shown = passes >= HighwayConfig.Run.minPasses
	local credits, xp = 0, 0
	local best = LeaderboardService.getOwn(player, "highway.alltime") or 0
	if shown then
		credits, xp = HighwayRun.pay(points, crashed)
		local paid = EconomyService.grant(player, { credits = credits, xp = xp, reason = "highway", silent = true })
		credits = if paid then paid.totalCredits else 0
		LeaderboardService.submit(player, "highway", points)
		LeaderboardService.submit(player, "highway_combo", passes)
		ProgressService.event(player, "highway_points", points)
		ProgressService.event(player, "highway_combo", passes)
	end
	Net.send(player, "HighwayEnd", {
		crashed = crashed,
		shown = shown,
		points = points,
		passes = passes,
		credits = credits,
		best = points > best,
	})
end

-- The player's run as the HUD sees it; nil when none is on.
function HighwayService.getRun(player: Player): HighwayRun.View?
	local entry = entries[player]
	if not entry or not HighwayRun.active(entry.run) then
		return nil
	end
	local _, velocity = VehicleService.getPose(player)
	return HighwayRun.view(entry.run, if velocity then velocity.Magnitude else 0, code3(player))
end

local function near(cframe: CFrame): { PursuitPasses.Car }
	local cars = {}
	for _, car in TrafficService.getCarsNear(cframe.Position, HighwayConfig.Pass.scanRadius) do
		local pose, velocity = TrafficService.getPose(car.id)
		if pose and velocity then
			table.insert(cars, { id = car.id, position = pose.Position, velocity = velocity })
		end
	end
	return cars
end

function HighwayService.step(dt: number)
	clock += dt
	for _, player in Players:GetPlayers() do
		local cframe, velocity = VehicleService.getPose(player)
		local entry = entries[player]
		if not cframe or not velocity or not counts(player) then
			if entry then
				HighwayService.finish(player, false)
				tracker:forget(player.UserId)
			end
			continue
		end
		if not entry then
			entry = { run = HighwayRun.new(), sentAt = 0 }
			entries[player] = entry
		end
		local speed = velocity.Magnitude
		if speed >= HighwayConfig.Pass.minSpeed then
			tracker:update(player.UserId, clock, cframe, velocity, near(cframe))
		end
		if HighwayRun.step(entry.run, dt, speed) then
			HighwayService.finish(player, false)
		end
	end
	for _, pass in tracker:settle(clock) do
		local player = Players:GetPlayerByUserId(pass.officer)
		local entry = if player then entries[player] else nil
		local _, velocity = nil, nil
		if player then
			_, velocity = VehicleService.getPose(player)
		end
		if player and entry and velocity then
			local points = HighwayRun.pass(entry.run, pass.gap, velocity.Magnitude, code3(player))
			ProgressService.event(player, "close_pass", 1)
			Net.send(player, "HighwayPass", points, pass.kind == "precision")
			entry.sentAt = -math.huge
		end
	end
	for player, entry in entries do
		if HighwayRun.active(entry.run) and clock - entry.sentAt >= HighwayConfig.SEND_INTERVAL then
			entry.sentAt = clock
			Net.send(player, "HighwayRun", HighwayService.getRun(player))
		end
	end
end

-- A hit ends the run. The claim can only cost the player who makes it.
local function onContact(player: Player)
	local entry = entries[player]
	tracker:cancel(player.UserId) -- clipping the car just squeezed past pays nothing
	if entry and HighwayRun.active(entry.run) then
		HighwayService.finish(player, true)
	end
end

function HighwayService.Init(_self: any)
	Net.on("ReportContact", onContact)
	Players.PlayerRemoving:Connect(function(player: Player)
		entries[player] = nil
		tracker:forget(player.UserId)
	end)
end

function HighwayService.Start(_self: any)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator = math.min(accumulator + dt, HighwayConfig.STEP * 3)
		while accumulator >= HighwayConfig.STEP do
			accumulator -= HighwayConfig.STEP
			HighwayService.step(HighwayConfig.STEP)
		end
	end)
end

return HighwayService
