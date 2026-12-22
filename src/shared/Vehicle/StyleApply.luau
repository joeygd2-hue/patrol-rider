--!strict
--[[
	StyleApply — puts the free-form garage options (Config/VehicleStyle) on a
	built vehicle model, after VehicleBuilder.applyLoadout. Works on the
	part-built and the mesh cars: colours go by the parts' `Skin` / `Panel`
	attributes, bolt-ons are small Kit parts marked Optional = "accessory" so
	the next applyLoadout removes them.

		StyleApply.dress(model, def, loadout, style, stages)
		    -- loadout + style + Tune_ attributes in one go (live in the bay,
		    -- on the deployed car, on preview models)

	Also written: attribute `Style` (all values) and `Dressed` (a counter,
	last), for clients that swap in other meshes: on a change of `Dressed`,
	copy the bolt-ons and call StyleApply.recolor with VehicleStyle.decode.
	`Underglow` is true when fitted. The glow starts dark; setUnderglow
	switches it (server: off duty only; bay: always).
	Costs at most MAX_INSTANCES instances. Never yields.
]]

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)
local Tuning = require(Shared.Config.Tuning)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Types = require(Shared.Types)
local VehicleBuilder = require(script.Parent.VehicleBuilder)
local Banner = require(script.Parent.Parts.Banner)
local Geometry = require(script.Parent.Parts.Geometry)
local Interior = require(script.Parent.Parts.Interior)
local Kit = require(script.Parent.Parts.Kit)
local Lamps = require(script.Parent.Parts.Lamps)
local Looks = require(script.Parent.Styles.Looks)

type Style = { [string]: string }

local StyleApply = {}

-- Everything fitted at once is 37; with the car it must stay inside
-- VehicleBuilder.INSTANCE_BUDGET (spec: garage/VehicleStyle).
StyleApply.MAX_INSTANCES = 38
-- Rim diameter factor per choice; rims poke through the tyre -> lower MAX_RATIO.
StyleApply.RIM_SCALE = { small = 0.92, stock = 1, plus1 = 1.08, plus2 = 1.15 } :: { [string]: number }
StyleApply.MAX_RATIO = 0.88

local SMOOTH = Enum.Material.SmoothPlastic
local DARK = Color3.fromRGB(24, 24, 27)
local ACCESSORY = "accessory"

-- Name of the model attribute that carries the style (VehicleStyle.encode),
-- so a client that swaps in other meshes can colour them the same way.
StyleApply.ATTRIBUTE = "Style"
-- Counts up each time a style has been applied: the moment to copy bolt-ons
-- and colours onto other meshes.
StyleApply.REVISION = "Dressed"

-- Colours every part under `model` that a style changes: paint, accents,
-- rims, calipers, lamp colours. Run it after the loadout colours.
function StyleApply.recolor(model: Instance, loadout: Types.Loadout, style: Style)
	local look = Looks.resolve(loadout)
	local body = VehicleStyle.color("paint", VehicleStyle.value(style, "paint"))
	local rim = VehicleStyle.color("rimColor", VehicleStyle.value(style, "rimColor"))
	local size = VehicleStyle.value(style, "rimSize")
	-- LampKind -> colour, for the lamps whose colour was changed
	local lamps: { [string]: Color3? } = {}
	if style.headlight then
		lamps.head = VehicleStyle.color("headlight", style.headlight)
	end
	if style.taillight then
		lamps.tail = VehicleStyle.color("taillight", style.taillight)
	end
	local caliper = VehicleStyle.color("caliper", VehicleStyle.value(style, "caliper"))
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local skin = part:GetAttribute("Skin")
		if skin == "paint" then
			local panel = part:GetAttribute("Panel") :: string? or "body"
			local value = style[panel]
			local accent = if value and VehicleStyle.get(panel) then VehicleStyle.color(panel, value) else nil
			if accent then
				part.Color = accent
				if value == "carbon" then
					part.Material = Enum.Material.Fabric -- reads as a weave
				end
			elseif body and (look.livery[panel] or "primary") == "primary" then
				part.Color = body
			end
		elseif skin == "rim" then
			if rim then
				part.Color = rim
			end
			local tire = part.Parent and part.Parent:FindFirstChild("Tire")
			-- a modelled rim keeps its size
			if size ~= "stock" and tire and tire:IsA("BasePart") and not part:IsA("MeshPart") then
				local ratio = math.min(look.rimRatio * (StyleApply.RIM_SCALE[size] or 1), StyleApply.MAX_RATIO)
				local d = tire.Size.Y * ratio
				part.Size = Vector3.new(part.Size.X, d, d)
			end
		elseif caliper and (skin == "caliper" or part.Name == "WheelCaliper") then
			part.Color = caliper
		end
		local kind = part:GetAttribute("LampKind")
		local lit = if type(kind) == "string" then lamps[kind] else nil
		if lit then
			part:SetAttribute("OnColor", lit)
		end
	end
end

local function hasSkin(model: Model, wanted: string): boolean
	for _, part in model:GetDescendants() do
		if part:GetAttribute("Skin") == wanted then
			return true
		end
	end
	return false
end

local function addCalipers(
	kit: Kit.Kit,
	body: Instance,
	def: VehicleCatalog.VehicleDef,
	chassisY: number,
	color: Color3
)
	local spec = def.body
	local r = spec.wheelRadius
	for name, anchor in Geometry.wheelAnchors(spec) :: any do
		local side = if anchor.X < 0 then -1 else 1
		local front = if string.sub(name, 1, 1) == "F" then 1 else -1
		Kit.part(
			kit,
			body,
			"Caliper" .. name,
			Vector3.new(0.08, r * 0.5, r * 0.24),
			-- trailing edge of the front discs, leading edge of the rear ones
			CFrame.new(anchor.X + side * (spec.wheelWidth / 2 + 0.03), anchor.Y + chassisY, anchor.Z + front * r * 0.42),
			color,
			SMOOTH,
			{ skin = "caliper", optional = ACCESSORY, shadow = false }
		)
	end
end

local function addUnderglow(kit: Kit.Kit, body: Instance, g: Geometry.Layout, color: Color3)
	local plate = Kit.part(
		kit,
		body,
		"Underglow",
		Vector3.new(g.W - 0.8, 0.05, g.L - 3),
		CFrame.new(0, g.ride - 0.03, 0),
		color,
		SMOOTH,
		{ transparency = 1, optional = ACCESSORY, shadow = false }
	)
	local light = Instance.new("SurfaceLight")
	light.Name = "Glow"
	light.Face = Enum.NormalId.Bottom
	light.Color = color
	light.Angle = 140
	light.Range = 9
	light.Brightness = 3
	light.Shadows = false
	light.Enabled = false
	light.Parent = plate
	for _, side in { -1, 1 } do
		Kit.part(
			kit,
			body,
			"UnderglowStrip",
			Vector3.new(0.08, 0.06, g.L - 5),
			CFrame.new(side * (g.W / 2 - 0.3), g.ride - 0.02, 0),
			color,
			SMOOTH,
			{ optional = ACCESSORY, shadow = false }
		)
	end
end

local function addSpotlight(kit: Kit.Kit, body: Instance, g: Geometry.Layout, both: boolean)
	for _, side in if both then { -1, 1 } else { -1 } do
		-- at the foot of the windscreen pillar, lens forward
		local at = CFrame.new(side * (g.gw / 2 + 0.28), g.belt + 0.32, g.wsBase + 0.45)
		Kit.part(
			kit,
			body,
			"Spotlight",
			Vector3.new(0.5, 0.46, 0.46),
			at * CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(206, 210, 216),
			Enum.Material.Metal,
			{
				shape = Enum.PartType.Cylinder,
				skin = "chrome",
				optional = ACCESSORY,
				reflectance = 0.35,
				shadow = false,
			}
		)
		Kit.part(
			kit,
			body,
			"SpotlightLens",
			Vector3.new(0.06, 0.38, 0.38),
			at * CFrame.new(0, 0, -0.26) * CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(232, 240, 248),
			Enum.Material.Glass,
			{ shape = Enum.PartType.Cylinder, optional = ACCESSORY, shadow = false }
		)
	end
end

local function addCabin(kit: Kit.Kit, body: Instance, g: Geometry.Layout, style: Style)
	local at = Interior.points(g)
	local radar = VehicleStyle.value(style, "radar")
	if radar ~= "none" then
		for _, x in if radar == "dual" then { 0.35, 1.25 } else { 0.35 } do
			Kit.part(
				kit,
				body,
				"RadarHead",
				Vector3.new(0.34, 0.2, 0.42),
				CFrame.new(x, at.dashTop + 0.1, at.dashFront + 0.5),
				DARK,
				SMOOTH,
				{ optional = ACCESSORY, shadow = false }
			)
		end
	end
	local computer = VehicleStyle.value(style, "computer")
	if computer ~= "none" then
		local laptop = computer == "laptop"
		local screen = CFrame.new(0.75, at.dashTop - 0.1, at.dashBack + 0.42) * CFrame.Angles(-0.25, -0.35, 0)
		Kit.part(
			kit,
			body,
			"Computer",
			Vector3.new(1, 0.68, 0.07),
			screen,
			DARK,
			SMOOTH,
			{ optional = ACCESSORY, shadow = false }
		)
		Kit.part(
			kit,
			body,
			"ComputerScreen",
			Vector3.new(0.88, 0.56, 0.03),
			screen * CFrame.new(0, 0, 0.05),
			Color3.fromRGB(36, 92, 170),
			Enum.Material.Neon,
			{ optional = ACCESSORY, shadow = false }
		)
		if laptop then
			Kit.part(
				kit,
				body,
				"ComputerKeys",
				Vector3.new(1, 0.08, 0.66),
				screen * CFrame.new(0, -0.36, 0.34),
				DARK,
				SMOOTH,
				{ optional = ACCESSORY, shadow = false }
			)
		end
	end
end

-- Applies a (sanitized) style to a model that already wears `loadout`.
function StyleApply.apply(model: Model, def: VehicleCatalog.VehicleDef, loadout: Types.Loadout, style: Style)
	local chassis = model.PrimaryPart
	local body = model:FindFirstChild("Body")
	if not chassis or not body then
		return
	end
	local g = Geometry.layout(def.body)
	local origin = chassis.CFrame * CFrame.new(0, -g.chassisY, 0)
	local kit = Kit.new(chassis, model:GetAttribute("Display") == true, origin)

	local caliper = VehicleStyle.color("caliper", VehicleStyle.value(style, "caliper"))
	if caliper and not hasSkin(model, "caliper") then
		addCalipers(kit, body, def, g.chassisY, caliper)
	end
	StyleApply.recolor(model, loadout, style)

	local glow = VehicleStyle.color("underglow", VehicleStyle.value(style, "underglow"))
	if glow then
		addUnderglow(kit, body, g, glow)
	end
	model:SetAttribute("Underglow", glow ~= nil)
	local spotlight = VehicleStyle.value(style, "spotlight")
	if spotlight ~= "none" then
		addSpotlight(kit, body, g, spotlight == "both")
	end
	addCabin(kit, body, g, style)
	local banner = VehicleStyle.value(style, "banner")
	if banner ~= "none" then
		local choice = VehicleStyle.choice("banner", banner) :: VehicleStyle.Choice
		local ink = VehicleStyle.color("bannerColor", VehicleStyle.value(style, "bannerColor")) :: Color3
		Banner.add(kit, body, g, string.upper(choice.name), ink)
	end

	local unit = VehicleStyle.value(style, "unit")
	VehicleBuilder.setText(model, "UnitNumber", if unit ~= "" then unit else GameConfig.DepartmentShort)
	model:SetAttribute(StyleApply.ATTRIBUTE, VehicleStyle.encode(style))
	model:SetAttribute(StyleApply.REVISION, ((model:GetAttribute(StyleApply.REVISION) :: number?) or 0) + 1)
end

-- Switches the underglow of a model on or off (no-op without one).
function StyleApply.setUnderglow(model: Model, on: boolean)
	for _, part in model:GetDescendants() do
		if part.Name == "UnderglowStrip" and part:IsA("BasePart") then
			part.Material = if on then Enum.Material.Neon else SMOOTH
		elseif part.Name == "Glow" and part:IsA("SurfaceLight") then
			part.Enabled = on
		end
	end
end

-- Loadout, style and tuning attributes on a built model.
function StyleApply.dress(
	model: Model,
	def: VehicleCatalog.VehicleDef,
	loadout: Types.Loadout,
	style: Style?,
	stages: Tuning.Stages?
)
	-- before the loadout: its attribute is what mesh rigs refresh on
	model:SetAttribute(StyleApply.ATTRIBUTE, VehicleStyle.encode(style or {}))
	VehicleBuilder.applyLoadout(model, def, loadout)
	-- lamps keep their colours through applyLoadout: back to the standard ones first
	for _, part in model:GetDescendants() do
		local kind = part:GetAttribute("LampKind")
		if type(kind) == "string" then
			local look = Lamps.looks[kind]
			part:SetAttribute("OnColor", look and look.on)
		end
	end
	StyleApply.apply(model, def, loadout, style or {})
	Tuning.write(model, stages)
end

return StyleApply
