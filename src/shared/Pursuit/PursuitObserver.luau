--!strict
--[[
	PursuitObserver — turns two server-observed poses into the numbers
	PursuitLogic works with. Pure geometry; line of sight is supplied by the
	caller (a server raycast against world geometry).

	"along" and "lateral" are measured in the SUSPECT's frame, in the ground
	plane: along > 0 means the officer is behind the suspect, lateral > 0
	means to its right.
]]

local PursuitTypes = require(script.Parent.PursuitTypes)

local PursuitObserver = {}

local function flatUnit(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	local magnitude = flat.Magnitude
	-- a zero vector has no direction (and .Unit would be NaN)
	if magnitude < 1e-4 then
		return nil
	end
	return flat / magnitude
end

-- Heading of a car in the ground plane: where it faces, else where it moves.
function PursuitObserver.heading(cframe: CFrame, velocity: Vector3): Vector3
	return flatUnit(cframe.LookVector) or flatUnit(velocity) or Vector3.new(0, 0, -1)
end

-- One officer's observation of the suspect.
function PursuitObserver.observe(
	officerId: number,
	officerCFrame: CFrame,
	officerVelocity: Vector3,
	suspectCFrame: CFrame,
	suspectVelocity: Vector3,
	lineOfSight: boolean
): PursuitTypes.Observation
	local forward = PursuitObserver.heading(suspectCFrame, suspectVelocity)
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local offset = officerCFrame.Position - suspectCFrame.Position
	return {
		id = officerId,
		distance = offset.Magnitude,
		along = -offset:Dot(forward),
		lateral = offset:Dot(right),
		relativeSpeed = officerVelocity:Dot(forward) - suspectVelocity:Dot(forward),
		speed = officerVelocity.Magnitude,
		lineOfSight = lineOfSight,
	}
end

-- True when `officerCFrame` is in position to initiate a stop on a car at
-- `targetCFrame`: close behind it and heading the same way.
function PursuitObserver.isBehind(
	officerCFrame: CFrame,
	targetCFrame: CFrame,
	targetVelocity: Vector3,
	range: number,
	minAlignment: number
): boolean
	local forward = PursuitObserver.heading(targetCFrame, targetVelocity)
	local offset = officerCFrame.Position - targetCFrame.Position
	if offset.Magnitude > range then
		return false
	end
	if -offset:Dot(forward) <= 0 then
		return false
	end
	local facing = flatUnit(officerCFrame.LookVector)
	return facing ~= nil and facing:Dot(forward) >= minAlignment
end

return PursuitObserver
