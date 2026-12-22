--!strict
--[[
	RoadMaterial — the uploaded PBR asphalt (assets/textures/road) with a
	dry/wet switch, once it exists.

	MaterialVariant map properties cannot be written by game scripts, so the
	variants named WorldConfig.RoadMaterial.dry / .wet are authored in
	default.project.json under MaterialService (maps from
	AssetRegistry.Images) after upload. When the dry variant exists, the
	Asphalt material is overridden with it on this client
	(MaterialService:SetBaseMaterialOverride); from `wetFrom` Workspace
	Wetness the wet variant (low roughness, puddles) takes over, back to dry
	below `dryBelow`. Without the variants nothing is changed: roads keep
	the built-in Asphalt plus RoadGrain overlays.
]]

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)

local MAT = WorldConfig.RoadMaterial

local RoadMaterial = {}

local applied: string? = nil
local wetShown = false

local function hasVariant(name: string): boolean
	local found = MaterialService:FindFirstChild(name, true)
	return found ~= nil and found:IsA("MaterialVariant")
end

-- The variant name to use at `wetness` given which variants exist, and the
-- new wet state (hysteresis between dryBelow and wetFrom); nil when the dry
-- variant is missing (no override). Pure apart from the variant lookup.
function RoadMaterial.choose(wetness: number, wasWet: boolean): (string?, boolean)
	if not hasVariant(MAT.dry) then
		return nil, false
	end
	local wet = if wasWet then wetness >= MAT.dryBelow else wetness >= MAT.wetFrom
	if wet and hasVariant(MAT.wet) then
		return MAT.wet, true
	end
	return MAT.dry, wet
end

-- True while the uploaded asphalt variant is in use (RoadGrain then draws
-- no overlays).
function RoadMaterial.active(): boolean
	return applied ~= nil
end

-- Applies the choice for `wetness`; calls the engine only on a change.
function RoadMaterial.update(wetness: number)
	local name, wet = RoadMaterial.choose(wetness, wetShown)
	wetShown = wet
	if name ~= nil and name ~= applied then
		MaterialService:SetBaseMaterialOverride(Enum.Material.Asphalt, name)
		applied = name
	end
end

return RoadMaterial
