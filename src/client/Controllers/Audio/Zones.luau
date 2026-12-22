--!strict
--[[
	Zones — which reverb preset the listener (camera) is in.

	1. A part tagged AudioMix.ZONE_TAG whose box contains the camera wins; its
	   string attribute AudioMix.ZONE_ATTRIBUTE names the preset ("tunnel",
	   "underpass", "garage", "open"; missing = "tunnel").
	2. Otherwise three rays from the camera: up (AudioMix.PROBE.up studs) and
	   left / right (PROBE.side). Only large geometry counts (Terrain, or a part
	   at least COVER_MIN studs across: a bridge deck, a tunnel wall), so trees,
	   lamp heads and cars never switch the reverb. AudioMath.classifyZone turns
	   the hits into "tunnel" / "underpass" / "open"; a hit on a tagged part
	   uses that part's preset.

	For world builders (L / S): tag tunnel ceilings, overpass decks or an
	invisible, non-collidable box around a tunnel / garage / customization bay
	with "AudioReverbZone" and set the attribute ReverbPreset. Untagged
	geometry still works through the probe. Does not yield.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioMath = require(Shared.Audio.AudioMath)
local AudioMix = require(Shared.Config.AudioMix)

local Zones = {}

Zones.COVER_MIN = 24 -- studs: smallest part dimension that counts as a roof or wall

local params: RaycastParams? = nil

local function presetOf(instance: Instance): string?
	if instance:HasTag(AudioMix.ZONE_TAG) then
		local value = instance:GetAttribute(AudioMix.ZONE_ATTRIBUTE)
		return if type(value) == "string" and value ~= "" then value else "tunnel"
	end
	return nil
end

local function large(instance: Instance): boolean
	if instance:IsA("Terrain") then
		return true
	end
	if instance:IsA("BasePart") then
		local size = instance.Size
		return math.max(size.X, size.Y, size.Z) >= Zones.COVER_MIN
	end
	return false
end

local function cast(origin: Vector3, direction: Vector3): (number?, string?)
	local p: RaycastParams = params or RaycastParams.new()
	if not params then
		p.FilterType = Enum.RaycastFilterType.Exclude
		params = p
	end
	local player = Players.LocalPlayer
	local character = if player then player.Character else nil
	p.FilterDescendantsInstances = if character then { character } else {}
	local ok, result = pcall(function(): RaycastResult?
		return Workspace:Raycast(origin, direction, p)
	end)
	if not ok or not result then
		return nil, nil
	end
	local hit = result.Instance
	if not hit or not large(hit) then
		return nil, nil
	end
	return result.Distance, presetOf(hit)
end

-- The preset a tagged zone box containing `position` asks for, or nil.
function Zones.containing(position: Vector3): string?
	for _, instance in CollectionService:GetTagged(AudioMix.ZONE_TAG) do
		if instance:IsA("BasePart") then
			local localPoint = instance.CFrame:PointToObjectSpace(position)
			local half = instance.Size / 2
			if
				math.abs(localPoint.X) <= half.X
				and math.abs(localPoint.Y) <= half.Y
				and math.abs(localPoint.Z) <= half.Z
			then
				return presetOf(instance)
			end
		end
	end
	return nil
end

-- The reverb preset at a listener pose (camera CFrame). Does not yield.
function Zones.classify(pose: CFrame): string
	local position = pose.Position
	local tagged = Zones.containing(position)
	if tagged then
		return tagged
	end
	local probe = AudioMix.PROBE
	local up, upPreset = cast(position, Vector3.new(0, probe.up, 0))
	if upPreset then
		return upPreset
	end
	if up == nil then
		return "open"
	end
	local right = pose.RightVector
	local flat = Vector3.new(right.X, 0, right.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(1, 0, 0)
	end
	flat = flat.Unit * probe.side
	local leftHit = cast(position, -flat)
	local rightHit = cast(position, flat)
	return AudioMath.classifyZone(up, leftHit, rightHit, nil, probe.up, probe.side)
end

return Zones
