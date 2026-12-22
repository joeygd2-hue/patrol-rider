--!strict
--[[
	PartBuilt — hides the part-built body of a car on this client, reversibly.

	The server's parts stay where they are (they replicate, carry the seat and
	are the fallback); here they only become invisible: LocalTransparencyModifier
	1, no shadow, surface guis off. Parts that share a name or a controller
	role with a mesh part are also renamed (`Built_<name>`) and lose their
	`Group` / `LampKind` attribute and wet-road tag, so the lights controller, RoadLights and
	Labels find the mesh part. `show` puts everything back.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldConfig = require(Shared.Config.WorldConfig)

local WET = WorldConfig.Tags.WetReflect

local PartBuilt = {}

PartBuilt.PREFIX = "Built_"
PartBuilt.CONTAINERS = { "Body", "Wheels", "Lightbar", "Lamps" }

type Saved = { name: string, shadow: boolean?, enabled: boolean?, group: any, lamp: any, wet: boolean? }
export type Hidden = { [Instance]: Saved }

-- Hides every part and gui under the car's containers that `keep` does not
-- hold. Call again after a loadout change: new parts are added.
function PartBuilt.hide(model: Model, hidden: Hidden, keep: { [Instance]: boolean })
	for _, containerName in PartBuilt.CONTAINERS do
		local container = model:FindFirstChild(containerName)
		if not container then
			continue
		end
		for _, instance in container:GetDescendants() do
			if hidden[instance] or keep[instance] or instance.Name == "Hub" then
				continue
			end
			if instance:IsA("BasePart") then
				hidden[instance] = {
					name = instance.Name,
					shadow = instance.CastShadow,
					group = instance:GetAttribute("Group"),
					lamp = instance:GetAttribute("LampKind"),
					wet = instance:HasTag(WET),
				}
				instance:RemoveTag(WET)
				instance.LocalTransparencyModifier = 1
				instance.CastShadow = false
				instance:SetAttribute("Group", nil)
				instance:SetAttribute("LampKind", nil)
				instance.Name = PartBuilt.PREFIX .. instance.Name
			elseif instance:IsA("SurfaceGui") and not keep[instance.Parent :: Instance] then
				hidden[instance] = { name = instance.Name, enabled = instance.Enabled }
				instance.Enabled = false
				instance.Name = PartBuilt.PREFIX .. instance.Name
			end
		end
	end
	for instance in hidden do
		if instance.Parent == nil then
			hidden[instance] = nil -- rebuilt by a loadout change
		end
	end
end

-- Shows the part-built car again.
function PartBuilt.show(hidden: Hidden)
	for instance, saved in hidden do
		instance.Name = saved.name
		if instance:IsA("BasePart") then
			instance.LocalTransparencyModifier = 0
			instance.CastShadow = saved.shadow == true
			instance:SetAttribute("Group", saved.group)
			instance:SetAttribute("LampKind", saved.lamp)
			if saved.wet then
				instance:AddTag(WET)
			end
		elseif instance:IsA("SurfaceGui") then
			instance.Enabled = saved.enabled == true
		end
		hidden[instance] = nil
	end
end

-- The part-built instance that was called `name`, nil when none is hidden.
function PartBuilt.find(hidden: Hidden, name: string): Instance?
	for instance, saved in hidden do
		if saved.name == name and instance.Parent ~= nil then
			return instance
		end
	end
	return nil
end

return PartBuilt
