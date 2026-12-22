--!strict
--[[
	Lamps — the twelve named lamp parts of a drivable car, in the `Lamps`
	model: HeadL HeadR TailL TailR BrakeL BrakeR ReverseL ReverseR
	IndicatorFL IndicatorFR IndicatorRL IndicatorRR.

	Each lamp carries attributes the EmergencyLightsController reads:
	`LampKind` ("head" | "tail" | "brake" | "reverse" | "indicator"),
	`OnColor`, `OffColor` (Color3) and `OffMaterial` (string). Built in the
	off state: a dark tinted lens, never grey (graphics library note 20).
	The lamp graphic follows the style's signature (`profile.lamp`).
]]

local Kit = require(script.Parent.Kit)
local Geometry = require(script.Parent.Geometry)

type Kit = Kit.Kit
type Layout = Geometry.Layout

local Lamps = {}

export type LampLook = { on: Color3, off: Color3, offMaterial: Enum.Material }

Lamps.looks = {
	head = {
		on = Color3.fromRGB(255, 248, 235),
		off = Color3.fromRGB(170, 182, 196),
		offMaterial = Enum.Material.Glass,
	},
	tail = {
		on = Color3.fromRGB(200, 22, 16),
		off = Color3.fromRGB(86, 12, 12),
		offMaterial = Enum.Material.SmoothPlastic,
	},
	brake = {
		on = Color3.fromRGB(255, 42, 30),
		off = Color3.fromRGB(96, 14, 14),
		offMaterial = Enum.Material.SmoothPlastic,
	},
	reverse = {
		on = Color3.fromRGB(255, 255, 250),
		off = Color3.fromRGB(150, 154, 160),
		offMaterial = Enum.Material.Glass,
	},
	indicator = {
		on = Color3.fromRGB(255, 150, 20),
		off = Color3.fromRGB(120, 66, 10),
		offMaterial = Enum.Material.SmoothPlastic,
	},
} :: { [string]: LampLook }

Lamps.NAMES = {
	"HeadL",
	"HeadR",
	"TailL",
	"TailR",
	"BrakeL",
	"BrakeR",
	"ReverseL",
	"ReverseR",
	"IndicatorFL",
	"IndicatorFR",
	"IndicatorRL",
	"IndicatorRR",
}

-- Lamp kind from a lamp part name ("HeadL" -> "head"), nil for other names.
function Lamps.kindOf(name: string): string?
	if string.sub(name, 1, 4) == "Head" then
		return "head"
	elseif string.sub(name, 1, 4) == "Tail" then
		return "tail"
	elseif string.sub(name, 1, 5) == "Brake" then
		return "brake"
	elseif string.sub(name, 1, 7) == "Reverse" then
		return "reverse"
	elseif string.sub(name, 1, 9) == "Indicator" then
		return "indicator"
	end
	return nil
end

-- Writes the lamp attributes and the off state onto an existing part.
function Lamps.tag(part: BasePart, kind: string)
	local look = Lamps.looks[kind]
	part:SetAttribute("LampKind", kind)
	part:SetAttribute("OnColor", look.on)
	part:SetAttribute("OffColor", look.off)
	part:SetAttribute("OffMaterial", look.offMaterial.Name)
	part:SetAttribute("Skin", "lamp")
	part.Color = look.off
	part.Material = look.offMaterial
end

-- Signature sizes (width fraction of body width, height) per lamp graphic.
local SIGNATURE = {
	twin = { head = Vector2.new(0.24, 0.22), tail = Vector2.new(0.2, 0.24) },
	bar = { head = Vector2.new(0.3, 0.16), tail = Vector2.new(0.26, 0.16) },
	slat = { head = Vector2.new(0.17, 0.3), tail = Vector2.new(0.16, 0.3) },
	slim = { head = Vector2.new(0.26, 0.13), tail = Vector2.new(0.24, 0.14) },
} :: { [string]: { head: Vector2, tail: Vector2 } }

local function lamp(kit: Kit, parent: Instance, name: string, size: Vector3, cf: CFrame)
	local kind = Lamps.kindOf(name) :: string
	local part =
		Kit.part(kit, parent, name, size, cf, Lamps.looks[kind].off, Lamps.looks[kind].offMaterial, { shadow = false })
	Lamps.tag(part, kind)
	if kind == "head" or kind == "tail" or kind == "brake" then
		-- WorldConfig.Tags.WetReflect: lit (Neon) lamps cast a streak on wet roads
		part:AddTag("WetReflect")
	end
end

-- Builds the twelve lamps into `parent` (the Lamps model). Never yields.
function Lamps.build(kit: Kit, parent: Instance, g: Layout)
	local sig = SIGNATURE[g.profile.lamp] or SIGNATURE.twin
	local W = g.W
	local band = g.fenderTop - g.archTop -- height of the front/rear sections

	local headW, headH = W * sig.head.X, math.min(sig.head.Y, math.max(band, 0.12) + 0.1)
	local headY = math.max(g.fenderTop - 0.05 - headH / 2, g.lipTop + 0.5)
	local zF = g.front - 0.04
	local tailW, tailH = W * sig.tail.X, math.min(sig.tail.Y, math.max(band, 0.12) + 0.1)
	local tailY = math.max(g.fenderTop - 0.05 - tailH / 2, g.lipTop + 0.5)
	local zR = g.rear + 0.04
	local brakeW = W * 0.08

	for _, side in { -1, 1 } do
		local s = if side < 0 then "L" else "R"
		local headX = side * (W / 2 - 0.2 - headW / 2)
		lamp(kit, parent, "Head" .. s, Vector3.new(headW, headH, 0.12), CFrame.new(headX, headY, zF))
		lamp(
			kit,
			parent,
			"IndicatorF" .. s,
			Vector3.new(0.4, 0.12, 0.1),
			CFrame.new(side * (W / 2 - 0.42), headY - headH / 2 - 0.11, zF + 0.01)
		)

		local tailX = side * (W / 2 - 0.15 - tailW / 2)
		lamp(kit, parent, "Tail" .. s, Vector3.new(tailW, tailH, 0.12), CFrame.new(tailX, tailY, zR))
		lamp(
			kit,
			parent,
			"Brake" .. s,
			Vector3.new(brakeW, tailH, 0.12),
			CFrame.new(tailX - side * (tailW / 2 + brakeW / 2 + 0.04), tailY, zR)
		)
		local lowY = tailY - tailH / 2 - 0.12
		lamp(
			kit,
			parent,
			"Reverse" .. s,
			Vector3.new(0.34, 0.14, 0.1),
			CFrame.new(side * (W / 2 - 0.85), lowY, zR - 0.01)
		)
		lamp(
			kit,
			parent,
			"IndicatorR" .. s,
			Vector3.new(0.3, 0.14, 0.1),
			CFrame.new(side * (W / 2 - 0.35), lowY, zR - 0.01)
		)
	end
end

return Lamps
