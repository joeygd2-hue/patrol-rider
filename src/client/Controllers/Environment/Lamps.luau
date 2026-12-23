--!strict
--[[
	Lamps — street-light lenses (tag StreetLight) and tunnel lamps (tag
	TunnelLight) for EnvironmentController:

	  * lenses glow (Neon, lens colour per kind) while it is night;
	  * only the nearest WorldConfig.Lights.maxActive SpotLights within
	    maxDistance ahead of the camera are enabled (lowMaxActive on
	    graphicsLow); lamps further than `behind` studs behind it stay off;
	  * tunnel PointLights: the nearest Tunnel.maxLights within lightDistance,
	    at any hour (Tunnel.lowMaxLights on graphicsLow).

	Tolerates streaming: lamps may be tracked / untracked at any time. No
	allocation in steady state.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)

-- The dark housing over a lens and the arm to its pole (World/Props/
-- StreetLights). Client parts, so two thousand of them do not count against
-- the replicated world; they hang on the lens and leave with it.
local function dress(head: BasePart, arm: Vector3)
	local function piece(name: string, size: Vector3, cframe: CFrame, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = Enum.Material.Metal
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = head
	end
	local colors = WorldConfig.Colors
	local top = head.CFrame.Position + arm
	local tip = Vector3.new(head.CFrame.Position.X, top.Y, head.CFrame.Position.Z)
	piece(
		"LampHousing",
		head.Size + Vector3.new(0.2, 0.15, 0.2),
		head.CFrame * CFrame.new(0, 0.4, 0),
		colors.LampHousing
	)
	piece("LightArm", Vector3.new(0.5, 0.5, (tip - top).Magnitude), CFrame.lookAt((tip + top) / 2, tip), colors.Metal)
end

-- Lamps whose housing and arm come with the modelled pole (World/Build/
-- RoadKit): the kinds of the median and of the ramps.
local MODELLED = { highway = true, sodium = true }
local modelled = false

-- A street-light lens; `position` is cached (anchored), `mark` = last cull
-- pass that selected it.
export type Lamp = {
	head: BasePart,
	light: Light?,
	position: Vector3,
	roadY: number, -- road height under the lamp (attribute RoadY)
	kind: string,
	lit: boolean,
	index: number,
	mark: number,
}

local LIGHTS = WorldConfig.Lights
local TUNNEL = WorldConfig.Tunnel

local Lamps = {}

local lamps: { Lamp } = {}
local lampOf: { [Instance]: Lamp } = {}
local tunnelLamps: { Lamp } = {}
local tunnelLampOf: { [Instance]: Lamp } = {}
local candidates: { number } = {} -- scratch: lamp indices within range
local distances: { number } = {} -- scratch: distance per lamp index
local cullMark = 0
local activeLights = 0
local activeTunnelLights = 0
local night = false

local function applyLampLook(lamp: Lamp)
	if lamp.head.Transparency >= 1 then
		return -- the light alone (motor pool yard): its lamp is a modelled piece
	end
	local look = LIGHTS.kinds[lamp.kind] or LIGHTS.kinds.sodium
	lamp.head.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
	lamp.head.Color = if night then look.lens else WorldConfig.Colors.LampOff
end

-- Writes the kind's light settings onto the SpotLight (config is the single
-- source, so a Studio tweak of WorldConfig.Lights.kinds applies to built lamps).
local function applyLightSettings(lamp: Lamp)
	local light = lamp.light
	local look = LIGHTS.kinds[lamp.kind]
	if light and look and (light:IsA("SpotLight") or light:IsA("SurfaceLight")) then
		light.Brightness = look.brightness
		light.Range = look.range
		light.Angle = look.angle
		light.Color = look.light
	end
end

local function remove(list: { Lamp }, map: { [Instance]: Lamp }, part: Instance)
	local lamp = map[part]
	if not lamp then
		return
	end
	map[part] = nil
	local last = list[#list]
	list[lamp.index] = last
	last.index = lamp.index
	list[#list] = nil
end

function Lamps.track(head: Instance)
	if not head:IsA("BasePart") or lampOf[head] then
		return
	end
	local kind = head:GetAttribute("Lamp")
	local position = head.CFrame.Position
	local roadY = head:GetAttribute("RoadY")
	local lamp: Lamp = {
		head = head,
		light = head:FindFirstChildOfClass("SpotLight") or head:FindFirstChildOfClass("SurfaceLight"),
		position = position,
		roadY = if typeof(roadY) == "number" then roadY else position.Y - 24,
		kind = if typeof(kind) == "string" then kind else "sodium",
		lit = false,
		index = #lamps + 1,
		mark = 0,
	}
	local light = lamp.light
	if light then
		light.Enabled = false -- the next cull pass enables it when it is among the nearest
	end
	applyLightSettings(lamp)
	local arm = head:GetAttribute("Arm")
	local covered = modelled and MODELLED[lamp.kind]
	if typeof(arm) == "Vector3" and not covered and not head:FindFirstChild("LampHousing") then
		dress(head, arm)
	end
	table.insert(lamps, lamp)
	lampOf[head] = lamp
	applyLampLook(lamp)
end

-- The modelled poles are up: drops the plain housings and arms there,
-- also for lamps that stream in later.
function Lamps.useModelledPoles()
	modelled = true
	for _, lamp in lamps do
		if MODELLED[lamp.kind] then
			for _, name in { "LampHousing", "LightArm" } do
				local part = lamp.head:FindFirstChild(name)
				if part then
					part:Destroy()
				end
			end
		end
	end
end

function Lamps.untrack(head: Instance)
	remove(lamps, lampOf, head)
end

function Lamps.trackTunnel(part: Instance)
	if not part:IsA("BasePart") or tunnelLampOf[part] then
		return
	end
	-- the light hangs on an attachment off the wall (Build/Structures)
	local light = part:FindFirstChildWhichIsA("PointLight", true)
	local lamp: Lamp = {
		head = part,
		light = light,
		position = part.CFrame.Position,
		roadY = part.CFrame.Position.Y - 20,
		kind = "tunnel",
		lit = false,
		index = #tunnelLamps + 1,
		mark = 0,
	}
	if light then
		light.Enabled = false
	end
	table.insert(tunnelLamps, lamp)
	tunnelLampOf[part] = lamp
end

function Lamps.untrackTunnel(part: Instance)
	remove(tunnelLamps, tunnelLampOf, part)
end

-- Switches every lens between its night and day look.
function Lamps.setNight(isNight: boolean)
	night = isNight
	for _, lamp in lamps do
		applyLampLook(lamp)
	end
end

local function byDistance(a: number, b: number): boolean
	return distances[a] < distances[b]
end

-- Enables the lights of at most `maxCount` lamps of `list`, nearest first,
-- within `maxDistance` of `origin` (none when `enabled` is false). With `look`
-- (unit), lamps more than `behind` studs behind `origin` are left out. Writes
-- Enabled only where it changes. Returns the number enabled.
local function cull(
	list: { Lamp },
	origin: Vector3,
	maxCount: number,
	maxDistance: number,
	enabled: boolean,
	look: Vector3?,
	behind: number?
): number
	table.clear(candidates)
	cullMark += 1
	if enabled then
		for index, lamp in list do
			local offset = lamp.position - origin
			local d = offset.Magnitude
			distances[index] = d
			if d <= maxDistance and not (look and offset:Dot(look) < -(behind or 0)) then
				table.insert(candidates, index)
			end
		end
		if #candidates > maxCount then
			table.sort(candidates, byDistance)
		end
		for rank = 1, math.min(#candidates, maxCount) do
			list[candidates[rank]].mark = cullMark
		end
	end
	local active = 0
	for _, lamp in list do
		local want = lamp.mark == cullMark
		if want then
			active += 1
		end
		if lamp.lit ~= want then
			lamp.lit = want
			local light = lamp.light
			if light then
				light.Enabled = want
			end
		end
	end
	return active
end

-- One cull pass around `origin` (the camera), which faces `look`.
function Lamps.cull(origin: Vector3, lowGraphics: boolean, look: Vector3?)
	activeLights = cull(
		lamps,
		origin,
		if lowGraphics then LIGHTS.lowMaxActive else LIGHTS.maxActive,
		LIGHTS.maxDistance,
		night,
		look,
		LIGHTS.behind
	)
	activeTunnelLights = cull(
		tunnelLamps,
		origin,
		if lowGraphics then TUNNEL.lowMaxLights else TUNNEL.maxLights,
		TUNNEL.lightDistance,
		true
	)
end

function Lamps.all(): { Lamp }
	return lamps
end

function Lamps.activeStreetLights(): number
	return activeLights
end

function Lamps.activeTunnelLights(): number
	return activeTunnelLights
end

return Lamps
