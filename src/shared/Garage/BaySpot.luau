--!strict
--[[
	BaySpot — where the customisation bay is. The world builder marks the ring
	with an Attachment tagged WorldConfig.Hub.slotTag, Slot = "BayCar"; its
	CFrame is the ground under the car, nose pointing into the bay (away from
	the door). Server (parking, exit) and client (scene, drive-in) share it.
]]

local CollectionService = game:GetService("CollectionService")

local WorldConfig = require(script.Parent.Parent.Config.WorldConfig)

local BaySpot = {}

-- Drive-in: how close to the ring centre and how slow (studs, studs/s) the
-- car must be. Triggers while passing by -> lower; drivers stop short -> raise.
BaySpot.TRIGGER_RADIUS = 13
BaySpot.TRIGGER_SPEED = 45
BaySpot.TRIGGER_HEIGHT = 10
-- The car leaves on the apron outside the door, nose to the avenue.
BaySpot.EXIT_DISTANCE = 80
-- The real car waits here while its owner is in the bay: under the floor,
-- out of everyone's way (the bay shows a local model).
BaySpot.PARK_DEPTH = 40

-- Ground CFrame of the ring, or nil while the world is not there.
function BaySpot.get(): CFrame?
	for _, attachment in CollectionService:GetTagged(WorldConfig.Hub.slotTag) do
		if attachment:GetAttribute("Slot") == "BayCar" and attachment:IsA("Attachment") then
			local parent = attachment.Parent
			if parent and parent:IsA("BasePart") then
				return parent.CFrame * attachment.CFrame
			end
		end
	end
	return nil
end

-- True when a car at `position` moving at `speed` has driven onto the ring.
function BaySpot.triggers(spot: CFrame, position: Vector3, speed: number): boolean
	local offset = spot:PointToObjectSpace(position)
	return speed <= BaySpot.TRIGGER_SPEED
		and math.abs(offset.Y) <= BaySpot.TRIGGER_HEIGHT
		and offset.X * offset.X + offset.Z * offset.Z <= BaySpot.TRIGGER_RADIUS * BaySpot.TRIGGER_RADIUS
end

-- Ground pose outside the door, facing the avenue.
function BaySpot.exit(spot: CFrame): CFrame
	return spot * CFrame.new(0, 0, BaySpot.EXIT_DISTANCE) * CFrame.Angles(0, math.pi, 0)
end

return BaySpot
