--!strict
--[[
	Interior — dashboard, steering wheel, seats and screens of the
	part-built car.

	Core parts: `Dash`, `SteeringWheel`, `SeatBack` and the two named screens
	other systems draw on: `ClusterScreen` (instrument cluster, in front of
	the driver) and `DashScreen` (centre terminal). Both screens face the
	driver: their SurfaceGui face is `Back` (+Z), recorded in a `Face`
	attribute so a mesh car can say otherwise.

	The dash is placed behind the windscreen slope and ahead of the steering
	wheel; the wheel sits in front of the seated driver.
]]

local Kit = require(script.Parent.Kit)
local Geometry = require(script.Parent.Geometry)
local Exterior = require(script.Parent.Exterior)

type Kit = Kit.Kit
type Layout = Geometry.Layout

local Interior = {}

local DASH = Color3.fromRGB(32, 32, 35)
local SEAT = Color3.fromRGB(40, 38, 36)
local SCREEN = Color3.fromRGB(8, 10, 14)
local WHEEL = Color3.fromRGB(26, 26, 28)
local ACCENT = Color3.fromRGB(90, 120, 255)
local SMOOTH = Enum.Material.SmoothPlastic

export type Points = {
	dashFront: number,
	dashBack: number,
	dashTop: number,
	wheelY: number,
	wheelZ: number,
}

-- Key interior positions for a layout (pure).
function Interior.points(g: Layout): Points
	local dashTop = g.belt + 0.3
	-- the windscreen surface is 0.35 above the belt this far behind its base
	local dashFront = g.wsBase + (g.wsTop - g.wsBase) * math.min(0.35 / g.gh, 0.9)
	local wheelZ = g.seatZ - 1.75
	local dashBack = math.max(math.min(dashFront + 1.0, wheelZ - 0.15), dashFront + 0.4)
	-- in front of the seated driver's chest (VehicleLooks.Occupant), at most just above the sill
	local wheelY = math.min(g.seatTop + 1.9, g.belt + 0.25)
	return { dashFront = dashFront, dashBack = dashBack, dashTop = dashTop, wheelY = wheelY, wheelZ = wheelZ }
end

local function seatBack(kit: Kit, parent: Instance, g: Layout, name: string, x: number, optional: string?)
	local rake = g.profile.seatRake
	local height = math.min(2.0, g.H - g.roofT - g.seatTop - 0.3)
	Kit.part(
		kit,
		parent,
		name,
		Vector3.new(1.7, height, 0.35),
		CFrame.new(x, g.seatTop, g.seatZ + 0.5) * CFrame.Angles(rake, 0, 0) * CFrame.new(0, height / 2, 0),
		SEAT,
		Enum.Material.Leather,
		{ skin = "seat", optional = optional }
	)
end

-- Builds the core interior into `parent` (the Body model). Never yields.
function Interior.core(kit: Kit, parent: Instance, g: Layout)
	local pts = Interior.points(g)
	local dashH = 0.75
	local depth = pts.dashBack - pts.dashFront
	Kit.part(
		kit,
		parent,
		"Dash",
		Vector3.new(g.gw - 0.2, dashH, depth),
		CFrame.new(0, pts.dashTop - dashH / 2, (pts.dashFront + pts.dashBack) / 2),
		DASH,
		SMOOTH,
		{ skin = "dash" }
	)
	local cluster = Kit.part(
		kit,
		parent,
		"ClusterScreen",
		Vector3.new(1.1, 0.42, 0.04),
		CFrame.new(g.seatX, pts.dashTop - 0.28, pts.dashBack + 0.02),
		SCREEN,
		Enum.Material.Glass,
		{ skin = "screen", shadow = false }
	)
	cluster:SetAttribute("Face", "Back")
	local terminal = Kit.part(
		kit,
		parent,
		"DashScreen",
		Vector3.new(0.85, 0.52, 0.04),
		CFrame.new(0.15, pts.dashTop - 0.36, pts.dashBack + 0.02),
		SCREEN,
		Enum.Material.Glass,
		{ skin = "screen", shadow = false }
	)
	terminal:SetAttribute("Face", "Back")
	-- cylinder axis is X: turn it to face the driver, then tilt the top away
	Kit.part(
		kit,
		parent,
		"SteeringWheel",
		Vector3.new(0.12, 1.15, 1.15),
		CFrame.new(g.seatX, pts.wheelY, pts.wheelZ)
			* CFrame.Angles(math.rad(-22), 0, 0)
			* CFrame.Angles(0, math.pi / 2, 0),
		WHEEL,
		SMOOTH,
		{ skin = "wheel", shape = Enum.PartType.Cylinder, shadow = false }
	)
	seatBack(kit, parent, g, "SeatBack", g.seatX, nil)
end

Interior.CORE_PARTS = 5

local function detail(
	kit: Kit,
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	skin: string
)
	Kit.part(kit, parent, name, size, cf, color, material, { skin = skin, optional = "detail", shadow = false })
end

-- Optional interior extras, most valuable first (same contract as Exterior.details).
Interior.details = {
	{
		name = "PassengerSeat",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			seatBack(kit, parent, g, "PassengerSeat", -g.seatX, "detail")
		end,
	},
	{
		name = "Console",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local pts = Interior.points(g)
			local len = math.max(g.seatZ + 0.4 - pts.dashBack, 0.6)
			detail(
				kit,
				parent,
				"Console",
				Vector3.new(0.7, 0.5, len),
				CFrame.new(0, g.seatTop + 0.25, pts.dashBack + len / 2),
				DASH,
				Enum.Material.SmoothPlastic,
				"dash"
			)
		end,
	},
	{
		name = "DoorCards",
		parts = 2,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local thick = Exterior.doorThickness(g)
			local len = g.archFrontR - g.archRearF - 0.3
			for _, side in { -1, 1 } do
				detail(
					kit,
					parent,
					if side < 0 then "DoorCardL" else "DoorCardR",
					Vector3.new(0.06, 0.5, len),
					CFrame.new(side * (g.W / 2 - thick - 0.03), g.belt - 0.2, (g.archRearF + g.archFrontR) / 2),
					DASH,
					Enum.Material.Leather,
					"interior"
				)
			end
		end,
	},
	{
		name = "RearBench",
		parts = 1,
		when = function(g: Layout): boolean
			return g.profile.doors >= 4
		end,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local height = math.min(1.7, g.H - g.roofT - g.seatTop - 0.4)
			detail(
				kit,
				parent,
				"RearBench",
				Vector3.new(g.gw - 0.7, height, 0.35),
				CFrame.new(0, g.seatTop + height / 2, math.min(g.seatZ + 3.1, g.rgTop + 0.2)),
				SEAT,
				Enum.Material.Leather,
				"seat"
			)
		end,
	},
	{
		name = "InteriorMirror",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			detail(
				kit,
				parent,
				"InteriorMirror",
				Vector3.new(0.7, 0.2, 0.06),
				CFrame.new(0, g.H - g.roofT - 0.25, g.wsTop + 0.15),
				WHEEL,
				Enum.Material.Glass,
				"dash"
			)
		end,
	},
	{
		name = "AmbientStrip",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local pts = Interior.points(g)
			detail(
				kit,
				parent,
				"AmbientStrip",
				Vector3.new(g.gw - 0.4, 0.06, 0.06),
				CFrame.new(0, pts.dashTop - 0.08, pts.dashBack + 0.03),
				ACCENT,
				Enum.Material.Neon,
				"ambient"
			)
		end,
	},
} :: { Exterior.Detail }

return Interior
