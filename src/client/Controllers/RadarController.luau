--!strict
--[[
	RadarController — the patrol car's traffic radar display state.

	At ≤ 10 Hz it scans TrafficController's cars from the local car
	(VehicleController) for both antennas with Radar/RadarMath: TARGET
	(nearest, exposed as `strongest`), FAST, LOCK, the patrol speed and the
	plate of the vehicle directly ahead. Auto-lock follows the player's
	radarThreshold setting (display units over the limit). Every lock is
	confirmed by the server (RadarLock → RadarService): a rejected lock
	clears, a confirmed one shows the server's speed. The client only
	displays; the server owns every speed.

	API (docs/ARCHITECTURE.md §6.4): getState, Changed, Alert, lock,
	clearLock, initiateStop, setAntennaEnabled.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local RadarConfig = require(Shared.Config.RadarConfig)
local RadarMath = require(Shared.Radar.RadarMath)
local Signal = require(Shared.Core.Signal)
local Types = require(Shared.Types)
local Units = require(Shared.Core.Units)
local ProfileController = require(script.Parent.ProfileController)
local TrafficController = require(script.Parent.TrafficController)
local VehicleController = require(script.Parent.VehicleController)

type Contact = Types.RadarContact

export type PlateRead = { carId: number, plate: string, range: number, suspect: boolean }

export type RadarState = {
	front: Types.RadarAntennaState,
	rear: Types.RadarAntennaState,
	patrolSpeed: number, -- studs/s, signed forward speed of the own car
	plate: PlateRead?,
}

local RadarController = {
	Priority = 70,
	Changed = Signal.new() :: Signal.Signal<>,
	-- (contact, antenna) auto-lock fired on a violator
	Alert = Signal.new() :: Signal.Signal<Contact, string>,
}

local ANTENNAS = { "front", "rear" }

local state: RadarState = {
	front = { enabled = true, strongest = nil, fastest = nil, locked = nil, lockedAt = nil },
	rear = { enabled = true, strongest = nil, fastest = nil, locked = nil, lockedAt = nil },
	patrolSpeed = 0,
	plate = nil,
}

local locks: { [string]: RadarMath.Lock? } = {}
local pending: { [string]: number } = {} -- antenna -> carId awaiting server confirmation
local targets: { RadarMath.Target } = {}
local accumulator = 0
local signature = ""

-- Current display state (read-only).
function RadarController.getState(): RadarState
	return state
end

-- Auto-lock threshold in studs/s from the radarThreshold setting.
local function threshold(): number
	local value = ProfileController.getSetting("radarThreshold")
	local unit = ProfileController.getSetting("speedUnit")
	if type(value) ~= "number" then
		return Units.fromMph(RadarConfig.DefaultThresholdMph)
	end
	return if unit == "kph" then Units.fromKph(value) else Units.fromMph(value)
end

local function antennaState(antenna: string): Types.RadarAntennaState
	return if antenna == "rear" then state.rear else state.front
end

local function publishLock(antenna: string)
	local lock = locks[antenna]
	local display = antennaState(antenna)
	display.locked = if lock then lock.contact else nil
	display.lockedAt = if lock then lock.lockedAt else nil
end

-- Asks the server to confirm a lock; clears it when rejected. Yields.
local function confirm(antenna: string, carId: number)
	pending[antenna] = carId
	local ok, accepted, speed, overLimit = Net.call("RadarLock", carId, antenna)
	if pending[antenna] ~= carId then
		return -- superseded
	end
	pending[antenna] = nil
	local lock = locks[antenna]
	if not lock or lock.contact.carId ~= carId then
		return
	end
	if ok and accepted == true and type(speed) == "number" then
		lock.contact.speed = speed
		if type(overLimit) == "number" then
			lock.contact.overLimit = overLimit
		end
	else
		locks[antenna] = nil
	end
	publishLock(antenna)
	RadarController.Changed:Fire()
end

local function startLock(antenna: string, contact: Contact, now: number)
	locks[antenna] = RadarMath.newLock(table.clone(contact), now)
	publishLock(antenna)
	task.spawn(confirm, antenna, contact.carId)
end

-- Locks FAST (else TARGET) on an antenna; pressing again releases.
function RadarController.lock(antenna: string)
	if locks[antenna] then
		RadarController.clearLock(antenna)
		return
	end
	local display = antennaState(antenna)
	local choice = RadarMath.manualChoice(display.strongest, display.fastest)
	if choice then
		startLock(antenna, choice, workspace:GetServerTimeNow())
		RadarController.Changed:Fire()
	end
end

-- Releases the lock on an antenna.
function RadarController.clearLock(antenna: string)
	locks[antenna] = nil
	pending[antenna] = nil
	publishLock(antenna)
	RadarController.Changed:Fire()
end

-- Turns an antenna on or off (off clears its readings and lock).
function RadarController.setAntennaEnabled(antenna: string, enabled: boolean)
	local display = antennaState(antenna)
	display.enabled = enabled
	if not enabled then
		display.strongest = nil
		display.fastest = nil
		locks[antenna] = nil
		publishLock(antenna)
	end
	RadarController.Changed:Fire()
end

-- Starts a stop on the locked car (front lock first). Yields. Returns ok,
-- incident id or error code ("no_lock" when nothing is locked).
function RadarController.initiateStop(): (boolean, any)
	local lock = locks.front or locks.rear
	if not lock then
		return false, "no_lock"
	end
	local ok, accepted, detail = Net.call("InitiateStop", lock.contact.carId)
	if not ok then
		return false, "unavailable"
	end
	return accepted == true, detail
end

local function readPlate(patrol: CFrame): PlateRead?
	local best: PlateRead? = nil
	local axis = RadarMath.axis(patrol, "front")
	local right = Vector3.new(-axis.Z, 0, axis.X)
	local spec = RadarConfig.Plate
	for _, view in TrafficController.getCars() do
		local offset = view.cframe.Position - patrol.Position
		local along = Vector3.new(offset.X, 0, offset.Z):Dot(axis)
		if
			along > 0
			and along <= spec.range
			and math.abs(offset:Dot(right)) <= spec.lateral
			and math.abs(offset.Y) < 12
		then
			local look = view.cframe.LookVector
			local heading = Vector3.new(look.X, 0, look.Z)
			if heading.Magnitude > 1e-3 and heading.Unit:Dot(axis) >= spec.alignment then
				if not best or along < best.range then
					best = { carId = view.id, plate = view.info.plate, range = along, suspect = view.info.suspect }
				end
			end
		end
	end
	return best
end

local function signatureOf(): string
	local parts = {}
	for _, antenna in ANTENNAS do
		local display = antennaState(antenna)
		for _, contact in { display.strongest, display.fastest, display.locked } do
			if contact then
				table.insert(
					parts,
					string.format(
						"%d:%d:%d",
						contact.carId,
						math.floor(contact.speed * 2),
						math.floor(contact.range / 10)
					)
				)
			else
				table.insert(parts, "-")
			end
		end
		table.insert(parts, if display.enabled then "1" else "0")
	end
	table.insert(parts, tostring(math.floor(state.patrolSpeed * 2)))
	table.insert(parts, if state.plate then state.plate.plate else "-")
	return table.concat(parts, "|")
end

-- One radar scan (called at UpdateRate). Does not yield.
function RadarController.scan()
	local drive = VehicleController.getState()
	local model = VehicleController.getModel()
	if not drive or not model then
		if state.front.strongest or state.rear.strongest or state.plate then
			for _, antenna in ANTENNAS do
				local display = antennaState(antenna)
				display.strongest, display.fastest = nil, nil
			end
			state.plate = nil
			RadarController.Changed:Fire()
		end
		return
	end
	local patrol = model:GetPivot()
	local patrolVelocity = patrol.LookVector * drive.speed
	state.patrolSpeed = drive.speed
	local count = 0
	for _, view in TrafficController.getCars() do
		count += 1
		local target = targets[count]
		if not target then
			target = { id = 0, position = Vector3.zero, velocity = Vector3.zero, speedLimit = 0 }
			targets[count] = target
		end
		target.id = view.id
		target.position = view.cframe.Position
		target.velocity = view.velocity
		target.speedLimit = view.speedLimit
	end
	local now = workspace:GetServerTimeNow()
	local limit = threshold()
	for _, antenna in ANTENNAS do
		local display = antennaState(antenna)
		if display.enabled then
			local target, fast = RadarMath.scan(patrol, patrolVelocity, antenna, targets, count)
			display.strongest, display.fastest = target, fast
			local lock = locks[antenna]
			if lock then
				-- reading of the locked car this scan (if still in the beam)
				local seen: Contact? = nil
				for index = 1, count do
					if targets[index].id == lock.contact.carId then
						seen = RadarMath.measure(patrol, patrolVelocity, antenna, targets[index])
						break
					end
				end
				if not RadarMath.updateLock(lock, seen, now) or not TrafficController.getCar(lock.contact.carId) then
					locks[antenna] = nil
				end
			else
				local candidate = RadarMath.autoLockChoice(target, fast, limit)
				if candidate then
					startLock(antenna, candidate, now)
					RadarController.Alert:Fire(candidate, antenna)
				end
			end
			publishLock(antenna)
		end
	end
	state.plate = readPlate(patrol)
	local current = signatureOf()
	if current ~= signature then
		signature = current
		RadarController.Changed:Fire()
	end
end

function RadarController.Start(_self: any)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		local interval = 1 / RadarConfig.UpdateRate
		if accumulator >= interval then
			accumulator = math.min(accumulator - interval, interval)
			RadarController.scan()
		end
	end)
end

return RadarController
