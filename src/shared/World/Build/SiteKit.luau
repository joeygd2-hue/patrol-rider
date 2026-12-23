--!strict
--[[
	SiteKit — small helpers for the hand-laid sites (headquarters, the motor
	pool yard and its garage): a named part, a part that glows at night, an
	attachment slot for client dressing, and the garage terminal.
]]

local Kit = require(script.Parent.Kit)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local AudioMix = require(script.Parent.Parent.Parent.Config.AudioMix)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit

local LOOKS = WorldConfig.NightLooks

local SiteKit = {}

export type Opts = {
	collide: boolean?,
	shadow: boolean?,
	transparency: number?,
	reflectance: number?,
	shape: Enum.PartType?,
	className: string?,
	category: string?,
}

function SiteKit.put(
	kit: Kit,
	name: string,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	opts: Opts?
): BasePart
	local o: Opts = opts or {}
	local p = kit:part(o.category or "Sites", {
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = o.collide,
		shadow = if o.shadow ~= nil then o.shadow else size.Y > 4,
		transparency = o.transparency,
		reflectance = o.reflectance,
		shape = o.shape,
		className = o.className,
		name = name,
	})
	return p
end

-- Painted (day) / Neon (night) part through the CatsEye night-look hook.
function SiteKit.nightNeon(kit: Kit, name: string, cframe: CFrame, size: Vector3, look: string): BasePart
	local p = SiteKit.put(kit, name, cframe, size, LOOKS[look].day, Enum.Material.SmoothPlastic, { shadow = false })
	p:SetAttribute("CatsEye", look)
	p:AddTag(WorldConfig.Tags.CatsEye)
	return p
end

-- A switched-off SpotLight on a small housing aimed at `target`, lit at
-- night by EnvironmentController (SignFlood).
function SiteKit.flood(kit: Kit, at: Vector3, target: Vector3)
	local housing = SiteKit.put(
		kit,
		"Flood",
		CFrame.lookAt(at, target),
		Vector3.new(1.4, 1, 1),
		WorldConfig.Colors.LampHousing,
		Enum.Material.Metal
	)
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Front
	light.Angle = WorldConfig.Hub.floodAngle
	light.Range = WorldConfig.Hub.floodRange
	light.Brightness = WorldConfig.Hub.floodBrightness
	light.Color = WorldConfig.Hub.interiorLight
	light.Shadows = false
	light.Enabled = false
	light.Parent = housing
	housing:AddTag(WorldConfig.Tags.SignFlood)
end

-- An Attachment slot for client dressing, parented to `anchor`.
function SiteKit.slot(anchor: BasePart, kind: string, name: string, world: CFrame)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = anchor.CFrame:ToObjectSpace(world)
	attachment:SetAttribute("Slot", kind)
	attachment.Parent = anchor
	attachment:AddTag(WorldConfig.Hub.slotTag)
end

-- The kiosk that opens the garage list.
function SiteKit.terminal(kit: Kit, at: CFrame)
	local kiosk = SiteKit.put(
		kit,
		"GarageTerminal",
		at * CFrame.new(0, 2.5, 0),
		Vector3.new(3, 5, 2),
		Color3.fromRGB(60, 64, 72),
		Enum.Material.Metal,
		{ collide = true }
	)
	kiosk:AddTag(GameConfig.Tags.GarageTerminal)
	SiteKit.put(
		kit,
		"Screen",
		at * CFrame.new(0, 4, -1.05),
		Vector3.new(2.4, 1.6, 0.1),
		Color3.fromRGB(90, 170, 255),
		Enum.Material.Neon,
		{ shadow = false }
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GaragePrompt"
	prompt.ActionText = "Open Motor Pool"
	prompt.ObjectText = "Garage Terminal"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.ClickablePrompt = true
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.UIOffset = Vector2.new(0, 0)
	prompt.Enabled = true
	prompt.Parent = kiosk
end

-- Marks parts as an audio reverb zone for the client's Audio/Zones ("tunnel",
-- "underpass", "garage").
function SiteKit.reverbZone(parts: { BasePart }, preset: string)
	for _, part in parts do
		part:AddTag(AudioMix.ZONE_TAG)
		part:SetAttribute(AudioMix.ZONE_ATTRIBUTE, preset)
	end
end

return SiteKit
