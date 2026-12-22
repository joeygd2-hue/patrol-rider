--!strict
--[[
	Accessories — loadout-driven bolt-ons of the part-built car: push bar,
	spoiler and door markings (livery text). One part per push bar or
	spoiler kind; markings are a SurfaceGui per door. All carry
	`Optional = "accessory"` so applyLoadout can rebuild them.
]]

local Kit = require(script.Parent.Kit)
local Geometry = require(script.Parent.Geometry)
local Labels = require(script.Parent.Labels)

type Kit = Kit.Kit
type Layout = Geometry.Layout

local Accessories = {}

Accessories.PUSHBARS = { "none", "bar", "guard", "ram" }
Accessories.SPOILERS = { "none", "lip", "ducktail", "wing", "roof" }

local BLACK = Color3.fromRGB(24, 24, 26)

-- Builds the push bar of `kind` (no-op for "none"). Never yields.
function Accessories.pushbar(kit: Kit, parent: Instance, kind: string, g: Layout)
	local opts: Kit.PartOptions = { skin = "trim", optional = "accessory" }
	if kind == "bar" then
		Kit.part(
			kit,
			parent,
			"PushBar",
			Vector3.new(g.W * 0.62, 0.3, 0.3),
			CFrame.new(0, g.lipTop + 0.8, g.front - 0.35),
			BLACK,
			Enum.Material.Metal,
			opts
		)
	elseif kind == "guard" then
		local h = (g.archTop - g.lipTop) * 0.9
		Kit.part(
			kit,
			parent,
			"PushBar",
			Vector3.new(g.W * 0.66, h, 0.22),
			CFrame.new(0, g.lipTop + h / 2 + 0.05, g.front - 0.32),
			BLACK,
			Enum.Material.DiamondPlate,
			opts
		)
	elseif kind == "ram" then
		Kit.part(
			kit,
			parent,
			"PushBar",
			Vector3.new(g.W * 0.5, 0.5, 0.42),
			CFrame.new(0, g.lipTop + 0.6, g.front - 0.4),
			BLACK,
			Enum.Material.Metal,
			{
				skin = "chrome",
				optional = "accessory",
				reflectance = 0.3,
			}
		)
	end
end

-- Builds the spoiler of `kind` (no-op for "none"). Painted like the body.
function Accessories.spoiler(kit: Kit, parent: Instance, kind: string, g: Layout)
	local opts: Kit.PartOptions = { skin = "paint", panel = "spoiler", optional = "accessory" }
	local white = Color3.fromRGB(236, 238, 242)
	local smooth = Enum.Material.SmoothPlastic
	if kind == "lip" then
		Kit.part(
			kit,
			parent,
			"Spoiler",
			Vector3.new(g.W - 0.6, 0.1, 0.35),
			CFrame.new(0, g.fenderTop + 0.13, g.rear - 0.25),
			white,
			smooth,
			opts
		)
	elseif kind == "ducktail" then
		Kit.part(
			kit,
			parent,
			"Spoiler",
			Vector3.new(g.W - 0.5, 0.26, 0.8),
			CFrame.new(0, g.fenderTop + 0.13, g.rear - 0.45),
			white,
			smooth,
			{
				skin = "paint",
				panel = "spoiler",
				optional = "accessory",
				shape = Enum.PartType.Wedge,
			}
		)
	elseif kind == "wing" then
		Kit.part(
			kit,
			parent,
			"Spoiler",
			Vector3.new(g.W - 0.4, 0.14, 0.75),
			CFrame.new(0, g.fenderTop + 0.42, g.rear - 0.5),
			white,
			smooth,
			opts
		)
	elseif kind == "roof" then
		Kit.part(
			kit,
			parent,
			"Spoiler",
			Vector3.new(g.gw, 0.1, 0.6),
			CFrame.new(0, g.H + 0.03, g.rgTop + 0.15),
			white,
			smooth,
			opts
		)
	end
end

-- Door text (livery markings) on both door skins; "" removes nothing and adds nothing.
function Accessories.markings(body: Instance, text: string, color: Color3)
	if text == "" then
		return
	end
	for _, entry in { { "DoorL", Enum.NormalId.Left }, { "DoorR", Enum.NormalId.Right } } do
		local door = body:FindFirstChild(entry[1] :: string)
		if door and door:IsA("BasePart") then
			local gui = Labels.gui("Markings", entry[2] :: Enum.NormalId, text, color, 160)
			local label = gui:FindFirstChild("Text") :: TextLabel
			label.Size = UDim2.fromScale(0.86, 0.26)
			label.Position = UDim2.fromScale(0.5, 0.3)
			gui:SetAttribute("Optional", "accessory")
			gui.Parent = door
		end
	end
end

return Accessories
