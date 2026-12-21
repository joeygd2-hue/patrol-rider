--!strict
-- STUB written by the lead so the project boots end to end. The owning
-- engineer replaces the body; the public signatures are the contract
-- (docs/ARCHITECTURE.md §6) and must stay compatible.

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

local CivilianBuilder = {}

CivilianBuilder.bodyCount = 1
CivilianBuilder.colorCount = 4

local COLORS = {
	{ name = "white", color = Color3.fromRGB(230, 230, 232) },
	{ name = "black", color = Color3.fromRGB(28, 28, 30) },
	{ name = "red", color = Color3.fromRGB(160, 30, 34) },
	{ name = "blue", color = Color3.fromRGB(36, 70, 150) },
}

-- Class and colour words for dispatch text, plus the footprint in studs.
function CivilianBuilder.describe(_bodyIndex: number, colorIndex: number): { class: string, color: string, length: number, width: number }
	local entry = COLORS[(colorIndex - 1) % #COLORS + 1]
	return { class = "sedan", color = entry.name, length = 17, width = 6.6 }
end

-- Anchored, low-part-count civilian car. PrimaryPart "Body"; the model pivot
-- sits on the road surface at the car's centre, LookVector = forward.
function CivilianBuilder.build(_bodyIndex: number, colorIndex: number, _plate: string?): Model
	local entry = COLORS[(colorIndex - 1) % #COLORS + 1]
	local model = Instance.new("Model")
	model.Name = "Civilian"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(6.6, 4, 17)
	body.CFrame = CFrame.new(0, 2.6, 0)
	body.Anchored = true
	body.Color = entry.color
	body.Material = Enum.Material.SmoothPlastic
	body.CollisionGroup = GameConfig.CollisionGroups.Traffic
	body.Parent = model
	model.PrimaryPart = body
	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

return CivilianBuilder
