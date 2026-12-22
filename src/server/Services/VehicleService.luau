--!strict
--[[
	VehicleService — player vehicles on the server.

	  * deploy: waits for WorldService.Ready, builds the car with
	    VehicleBuilder.build + GarageService.getLoadout, places it on a spawn
	    point at ride height, seats the character and gives the driver
	    network ownership explicitly (never trust seat-based ownership).
	  * DriveSeat occupancy: the owner may drive (ownership to them); anyone
	    else is unseated. A vacant car is server-owned (un-stealable).
	  * Emergency state (SetEmergency, SetHorn) and turn signals
	    (SetTurnSignal) as model attributes; siren
	    tones validated against GameConfig.SirenTones.
	  * RequestRecover: back onto the nearest lane, facing its direction.
	  * Motion validation at 10 Hz (Vehicle/MotionValidator, leaky bucket):
	    on a trip -> Violation, ownership reclaimed, velocities zeroed, car
	    reset to the nearest lane; ownership returns after RETURN_DELAY.
	  * Odometer: travel the validator accepted adds up per car; every
	    ODOMETER_INTERVAL, on despawn and before the last save it goes out as
	    `Driven` (ProgressService adds it to the profile) and as the model
	    attribute OdometerMiles.
	  * Cleanup when the player leaves or the character dies.
	  * GameConfig.Debug.AutoDeploy: deploys the profile's active vehicle at
	    the HQ spawn once profile and character are both ready.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local ChassisTuning = require(Shared.Vehicle.ChassisTuning)
local MotionValidator = require(Shared.Vehicle.MotionValidator)
local Net = require(Shared.Core.Net)
local Odometer = require(Shared.Vehicle.Odometer)
local Signal = require(Shared.Core.Signal)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Staging = require(Shared.World.Build.Staging)
local WorldData = require(Shared.World.WorldData)
local DataService = require(script.Parent.DataService)
local GarageService = require(script.Parent.GarageService)
local WorldService = require(script.Parent.WorldService)

local log = Log.scope("Vehicles")

local Attr = GameConfig.VehicleAttributes

-- Seconds a deploy request waits for the world build before it gives up.
-- One car's spot on a lane when players deploy or recover next to each other.
local SPOT_WIDTH = 10 -- studs across (lanes are 14 apart)
local SPOT_LENGTH = 25 -- studs along (the longest car, the pickup, is 21.1)
local MAX_QUEUE = 6 -- car lengths to look behind before giving up
local DEPLOY_WORLD_TIMEOUT = 90

local VehicleService = {
	Priority = 30,
	Deployed = Signal.new() :: Signal.Signal<Player, Model, string>,
	Removed = Signal.new() :: Signal.Signal<Player>,
	Violation = Signal.new() :: Signal.Signal<Player, string>,
	Driven = Signal.new() :: Signal.Signal<Player, string, number, number>, -- vehicle id, studs and top speed (studs/s) since the last one
}

VehicleService.VALIDATION_INTERVAL = 0.1 -- seconds (10 Hz)
VehicleService.RETURN_DELAY = 2 -- seconds of server ownership after a reset
VehicleService.ODOMETER_INTERVAL = 5 -- seconds between odometer reports
VehicleService.PACE_SECONDS = 1 -- a top speed counts when it is held this long
-- The chassis box on walls and road: it slides and does not bounce. The
-- default (elasticity 0.5) threw a car that touched down into the air again.
local CHASSIS_SURFACE = { density = 0.7, friction = 0.15, elasticity = 0, weight = 100 }
local MOVE_GRACE = 1.5 -- seconds without motion scoring after a server move
local RECOVER_RANGE = 400 -- studs searched for a lane

-- One second of driving: the held speed is the lower of the distance covered
-- and the slowest reading, so neither a lag jump nor one false reading counts.
type Pace = { seconds: number, studs: number, slowest: number }

type Entry = {
	model: Model,
	root: BasePart,
	seat: VehicleSeat?,
	vehicleId: string,
	comHeight: number,
	config: MotionValidator.Config,
	track: MotionValidator.Track,
	odometer: Odometer.State,
	unreported: number, -- studs driven since the last Driven
	reportAt: number, -- clock of the next report
	pace: Pace,
	fastest: number, -- best held speed since the last Driven, studs/s
	connections: { RBXScriptConnection },
	serverHeldUntil: number,
}

local entries: { [Player]: Entry } = {}
local deploying: { [Player]: boolean } = {}
local clock = 0
local accumulator = 0

-- The player's current vehicle model, or nil.
function VehicleService.getVehicle(player: Player): Model?
	local entry = entries[player]
	return if entry then entry.model else nil
end

-- Catalog id of the player's current vehicle, or nil.
function VehicleService.getVehicleId(player: Player): string?
	local entry = entries[player]
	return if entry then entry.vehicleId else nil
end

-- Server-observed pose and velocity (studs/s) of the car the player is driving.
function VehicleService.getPose(player: Player): (CFrame?, Vector3?)
	local entry = entries[player]
	if not entry or not entry.root.Parent then
		return nil, nil
	end
	return entry.root.CFrame, entry.root.AssemblyLinearVelocity
end

-- Light stage (GameConfig.LightStage) and siren tone id of the player's car.
function VehicleService.getEmergency(player: Player): (number, string)
	local entry = entries[player]
	if not entry then
		return 0, "off"
	end
	local model = entry.model
	return (model:GetAttribute(Attr.LightStage) :: number?) or 0,
		(model:GetAttribute(Attr.SirenTone) :: string?) or "off"
end

local function driverOf(seat: VehicleSeat?): Player?
	local humanoid = seat and seat.Occupant
	local character = humanoid and humanoid.Parent
	if not character or not character:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(character)
end

local function setOwner(entry: Entry, player: Player?)
	local root = entry.root
	if not root.Parent or root.Anchored then
		return
	end
	local ok = root:CanSetNetworkOwnership()
	if ok then
		root:SetNetworkOwner(player)
	end
end

-- Moves the car to `pose` (road surface, facing travel) at ride height, at rest.
local function place(entry: Entry, pose: CFrame)
	entry.model:PivotTo(pose * CFrame.new(0, entry.comHeight, 0))
	entry.root.AssemblyLinearVelocity = Vector3.zero
	entry.root.AssemblyAngularVelocity = Vector3.zero
	MotionValidator.grace(entry.track, clock, MOVE_GRACE)
end

-- True when another player's car stands on the spot at `pose` (same lane).
local function isTaken(pose: CFrame, ignore: Entry?): boolean
	for _, other in entries do
		if other ~= ignore and other.root.Parent then
			local offset = pose:PointToObjectSpace(other.root.CFrame.Position)
			if math.abs(offset.X) < SPOT_WIDTH / 2 and math.abs(offset.Z) < SPOT_LENGTH and math.abs(offset.Y) < 12 then
				return true
			end
		end
	end
	return false
end

-- The first pose no other player's car stands on; when all are taken, one or
-- more car lengths behind them on the same lanes.
local function clearPose(poses: { CFrame }, ignore: Entry?): CFrame
	for back = 0, MAX_QUEUE do
		for _, pose in poses do
			local spot = pose * CFrame.new(0, 0, back * SPOT_LENGTH)
			if not isTaken(spot, ignore) then
				return spot
			end
		end
	end
	return poses[1]
end

-- Deploy poses for a spawn id; without one, every staging bay that faces the
-- same way as the first (so players line up instead of stacking).
local function deployPoses(spawnId: string?): { CFrame }
	local first = WorldService.getSpawn(spawnId)
	local poses = { first.cframe }
	if spawnId == nil then
		for _, spawn in WorldService.getSpawns() do
			local sameWay = spawn.cframe.LookVector:Dot(first.cframe.LookVector) > 0.9
			if spawn ~= first and spawn.kind == first.kind and sameWay then
				table.insert(poses, spawn.cframe)
			end
		end
	end
	return poses
end

-- Pose on the nearest lane to `position` (facing travel), or the first start bay.
local function nearestRoadPose(position: Vector3, forward: Vector3?): CFrame
	local graph = WorldData.get().graph
	local hit = graph:nearest(position, RECOVER_RANGE, forward)
	if hit then
		return graph:sampleCFrame(hit.laneId, hit.s)
	end
	return WorldService.getSpawn(nil).cframe
end

-- Sends out what the car has been driven since the last report.
local function reportDistance(player: Player, entry: Entry)
	entry.reportAt = clock + VehicleService.ODOMETER_INTERVAL
	local studs = entry.unreported
	if studs <= 0 then
		return
	end
	local fastest = entry.fastest
	entry.unreported = 0
	entry.fastest = 0
	entry.model:SetAttribute(Attr.OdometerMiles, Odometer.attribute(entry.odometer.total))
	VehicleService.Driven:Fire(player, entry.vehicleId, studs, fastest)
end

-- Adds one validated sample (`moved` studs in `dt` seconds) to the held speed.
local function pace(entry: Entry, dt: number, moved: number, speed: number)
	local window = entry.pace
	window.seconds += dt
	window.studs += moved
	window.slowest = math.min(window.slowest, speed)
	if window.seconds >= VehicleService.PACE_SECONDS - 1e-6 then
		entry.fastest = math.max(entry.fastest, math.min(window.studs / window.seconds, window.slowest))
		window.seconds, window.studs, window.slowest = 0, 0, math.huge
	end
end

function VehicleService.despawn(player: Player)
	local entry = entries[player]
	if not entry then
		return
	end
	reportDistance(player, entry)
	entries[player] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
	entry.model:Destroy()
	VehicleService.Removed:Fire(player)
end

-- Parks the player's car at `pose` (centre of mass), anchored and server
-- owned, until `release` (customisation bay). The driver gets out.
function VehicleService.hold(player: Player, pose: CFrame): boolean
	local entry = entries[player]
	if not entry or not entry.root.Parent then
		return false
	end
	entry.serverHeldUntil = math.huge -- no validation, no ownership hand-back
	setOwner(entry, nil)
	local humanoid = entry.seat and entry.seat.Occupant
	if humanoid then
		humanoid.Sit = false
	end
	entry.root.AssemblyLinearVelocity = Vector3.zero
	entry.root.AssemblyAngularVelocity = Vector3.zero
	entry.root.Anchored = true
	entry.model:PivotTo(pose)
	return true
end

-- True while the player's car is parked by `hold`.
function VehicleService.isHeld(player: Player): boolean
	local entry = entries[player]
	return entry ~= nil and entry.serverHeldUntil == math.huge
end

-- Ends a `hold`: the car stands on the ground at `pose` (or a car length or
-- more behind it when that spot is taken) with its owner at the wheel.
function VehicleService.release(player: Player, pose: CFrame): boolean
	local entry = entries[player]
	if not entry or entry.serverHeldUntil ~= math.huge or not entry.root.Parent then
		return false
	end
	entry.root.Anchored = false
	place(entry, clearPose({ pose }, entry))
	entry.serverHeldUntil = 0
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if entry.seat and humanoid then
		entry.seat:Sit(humanoid)
	end
	setOwner(entry, player)
	return true
end

-- Puts the player's car back on the nearest lane (stuck / flipped / reset).
function VehicleService.recover(player: Player): boolean
	local entry = entries[player]
	if not entry or not entry.root.Parent or entry.serverHeldUntil == math.huge then
		return false
	end
	local frame = entry.root.CFrame
	place(entry, clearPose({ nearestRoadPose(frame.Position, frame.LookVector) }, entry))
	return true
end

local function onOccupant(player: Player, entry: Entry)
	local seat = entry.seat
	local driver = driverOf(seat)
	if driver == player then
		if clock >= entry.serverHeldUntil then
			setOwner(entry, player)
		end
	elseif driver ~= nil then
		-- only the owner drives their car
		local humanoid = seat and seat.Occupant
		if humanoid then
			humanoid.Sit = false
		end
		setOwner(entry, nil)
	else
		setOwner(entry, nil)
	end
end

-- Spawns the player's vehicle at a spawn point (default HQ) and seats the
-- character. Yields until the world is built. `trial`: a test drive, the car
-- need not be owned. Returns ok, errorCode.
function VehicleService.deploy(player: Player, vehicleId: string, spawnId: string?, trial: boolean?): (boolean, string?)
	local def = VehicleCatalog.get(vehicleId)
	if not def then
		return false, "unknown_vehicle"
	end
	if not trial and not GarageService.ownsVehicle(player, vehicleId) then
		return false, "not_owned"
	end
	if deploying[player] then
		return false, "busy"
	end
	deploying[player] = true
	-- wait for the world, but not forever: a failed build must not hang the menu
	local waited = 0
	while not WorldService.isReady() and waited < DEPLOY_WORLD_TIMEOUT and player.Parent ~= nil do
		waited += task.wait(0.25)
	end
	deploying[player] = nil
	if not WorldService.isReady() then
		return false, "world_not_ready"
	end
	if player.Parent == nil then
		return false, "left"
	end

	VehicleService.despawn(player)
	local loadout, plate = GarageService.getLoadout(player, vehicleId)
	local model = VehicleBuilder.build(def, loadout, { plate = plate })
	model:SetAttribute(Attr.OwnerUserId, player.UserId)
	model:SetAttribute(Attr.VehicleId, vehicleId)
	model:SetAttribute(Attr.LightStage, 0)
	model:SetAttribute(Attr.SirenTone, "off")
	model:SetAttribute(Attr.Horn, false)
	model:SetAttribute(Attr.TurnSignal, "off")
	model:SetAttribute(Attr.Plate, plate)
	GarageService.dress(player, vehicleId, model)
	model:AddTag(GameConfig.Tags.PlayerVehicle)
	local profile = DataService.getProfile(player)
	local owned = profile and profile.vehicles[vehicleId]
	local odometer = Odometer.new(if owned then owned.odometer else 0)
	model:SetAttribute(Attr.OdometerMiles, Odometer.attribute(odometer.total))
	local root = model.PrimaryPart :: BasePart
	local surface = CHASSIS_SURFACE
	root.CustomPhysicalProperties =
		PhysicalProperties.new(surface.density, surface.friction, surface.elasticity, surface.weight, surface.weight)
	local seatInstance = model:FindFirstChild(GameConfig.VehicleParts.Seat)
	local seat = if seatInstance and seatInstance:IsA("VehicleSeat") then seatInstance else nil

	local entry: Entry = {
		model = model,
		root = root,
		seat = seat,
		vehicleId = vehicleId,
		comHeight = def.chassis.geometry.comHeight,
		config = MotionValidator.config(ChassisTuning.topSpeed(def.chassis, model)),
		track = MotionValidator.newTrack(),
		odometer = odometer,
		unreported = 0,
		reportAt = clock + VehicleService.ODOMETER_INTERVAL,
		pace = { seconds = 0, studs = 0, slowest = math.huge },
		fastest = 0,
		connections = {},
		serverHeldUntil = 0,
	}
	place(entry, clearPose(deployPoses(spawnId), entry))
	model.Parent = workspace:FindFirstChild(GameConfig.Folders.Vehicles) or workspace
	entries[player] = entry

	-- parts fitted later change the speed the validator accepts
	table.insert(
		entry.connections,
		model.AttributeChanged:Connect(function(name: string)
			if ChassisTuning.isAttribute(name) then
				entry.config = MotionValidator.config(ChassisTuning.topSpeed(def.chassis, model))
			end
		end)
	)
	if seat then
		table.insert(
			entry.connections,
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				if entries[player] == entry then
					onOccupant(player, entry)
				end
			end)
		)
	end
	setOwner(entry, player)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if seat and humanoid then
		seat:Sit(humanoid)
	end

	log.info("%s deployed %s", player.Name, vehicleId)
	VehicleService.Deployed:Fire(player, model, vehicleId)
	return true, nil
end

-- Validates every client-owned car once (called at VALIDATION_INTERVAL).
function VehicleService.validate()
	for player, entry in entries do
		local root = entry.root
		if not root.Parent then
			continue
		end
		if clock < entry.serverHeldUntil then
			continue
		end
		if entry.serverHeldUntil > 0 then
			-- reset period over: hand the car back if its owner is driving
			entry.serverHeldUntil = 0
			if driverOf(entry.seat) == player then
				setOwner(entry, player)
			end
		end
		if root:GetNetworkOwner() ~= player then
			MotionValidator.grace(entry.track, clock, 0)
			continue
		end
		local frame = root.CFrame
		local position = frame.Position
		local velocity = root.AssemblyLinearVelocity
		local spin = root.AssemblyAngularVelocity.Magnitude
		local reason = MotionValidator.check(
			entry.track,
			entry.config,
			clock,
			position.X,
			position.Y,
			position.Z,
			velocity.X,
			velocity.Y,
			velocity.Z,
			spin
		)
		if reason then
			log.warn("%s motion violation: %s", player.Name, reason)
			setOwner(entry, nil)
			entry.serverHeldUntil = clock + VehicleService.RETURN_DELAY
			local finite = position.X == position.X and math.abs(position.X) < 1e7 and math.abs(position.Z) < 1e7
			local anchor = if finite then position else WorldService.getSpawn(nil).cframe.Position
			place(entry, clearPose({ nearestRoadPose(anchor, nil) }, entry))
			VehicleService.Violation:Fire(player, reason)
		else
			entry.unreported += Odometer.add(entry.odometer, entry.track.moved)
			pace(entry, VehicleService.VALIDATION_INTERVAL, entry.track.moved, entry.track.speed)
		end
		if clock >= entry.reportAt then
			reportDistance(player, entry)
		end
	end
end

-- Advances the validation clock by `dt` seconds (Heartbeat).
function VehicleService.step(dt: number)
	clock += dt
	accumulator += dt
	if accumulator >= VehicleService.VALIDATION_INTERVAL then
		accumulator = math.min(accumulator - VehicleService.VALIDATION_INTERVAL, VehicleService.VALIDATION_INTERVAL)
		VehicleService.validate()
	end
end

local function autoDeploy(player: Player)
	if not GameConfig.Debug.AutoDeploy or entries[player] or deploying[player] then
		return
	end
	local profile = DataService.getProfile(player)
	local character = player.Character
	if not profile or not character then
		return
	end
	local vehicleId = profile.activeVehicle
	task.spawn(function()
		local ok, errorCode = VehicleService.deploy(player, vehicleId, nil)
		if not ok then
			log.warn("auto-deploy of %s for %s failed: %s", vehicleId, player.Name, tostring(errorCode))
		end
	end)
end

local function watchPlayer(player: Player)
	local function onCharacter(character: Model)
		local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				VehicleService.despawn(player)
			end)
		end
		autoDeploy(player)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function VehicleService.Init(_self: any)
	Net.handle("RequestDeploy", function(player: Player, vehicleId: string, spawnId: string?)
		return VehicleService.deploy(player, vehicleId, spawnId)
	end)
	Net.on("RequestDespawn", function(player: Player)
		VehicleService.despawn(player)
		-- the menu films the staging area: the player has to be there for it to stream in
		local home = Staging.home(WorldData.get().plan)
		local character = player.Character
		if home and character then
			character:PivotTo(home * CFrame.new(0, 4, 0))
		end
	end)
	Net.on("RequestRecover", function(player: Player)
		VehicleService.recover(player)
	end)
	Net.on("SetEmergency", function(player: Player, stage: number, tone: string)
		local entry = entries[player]
		if not entry then
			return
		end
		if tone ~= "off" and not table.find(GameConfig.SirenTones, tone) then
			return
		end
		local model = entry.model
		model:SetAttribute(Attr.LightStage, stage)
		model:SetAttribute(Attr.SirenTone, if stage >= GameConfig.LightStage.Code3 then tone else "off")
	end)
	Net.on("SetHorn", function(player: Player, on: boolean)
		local entry = entries[player]
		if entry then
			entry.model:SetAttribute(Attr.Horn, on)
		end
	end)
	Net.on("SetTurnSignal", function(player: Player, mode: string)
		local entry = entries[player]
		if entry then
			entry.model:SetAttribute(Attr.TurnSignal, mode)
		end
	end)
	DataService.ProfileReleasing:Connect(function(player: Player)
		local entry = entries[player]
		if entry then
			reportDistance(player, entry)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		deploying[player] = nil
		VehicleService.despawn(player)
	end)
end

function VehicleService.Start(_self: any)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	DataService.ProfileLoaded:Connect(function(player: Player)
		autoDeploy(player)
	end)
	RunService.Heartbeat:Connect(VehicleService.step)
end

return VehicleService
