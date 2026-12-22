--!strict
--[[
	LandmarkRecipes (part 1) — Meridian Arena, the Skyneedle broadcast tower,
	the Windward Ridge wind farm and the Riverlight Wheel. Original designs,
	built only from parts, neon, lights and beams.

	A recipe fills a Pieces collector in the landmark's frame (origin on the
	ground at the centre; local -Z faces the Beltway) and returns its
	animation groups. `P.near = true` marks detail pieces (built only within
	DressingConfig.landmarkNear); the rest is the silhouette seen from afar.
]]

local Pieces = require(script.Parent.Pieces)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)

type Collector = Pieces.Collector

export type Anim = {
	group: string,
	kind: "spin" | "orbit",
	pivot: CFrame,
	rpm: number,
}

export type Recipe = {
	half: Vector2, -- footprint half size (X, Z) at scale 1, for placement
	build: (P: Collector, frame: CFrame, scale: number) -> { Anim },
}

local Recipes: { [string]: Recipe } = {}

local UP_AXIS = CFrame.Angles(0, 0, math.pi / 2) -- a pivot whose X axis is world +Y

local function point(frame: CFrame, x: number, y: number, z: number): Vector3
	return frame * Vector3.new(x, y, z)
end

-- Meridian Arena: a stadium bowl with an LED ribbon, floodlight masts, a
-- name board facing the Beltway and two sky searchlights at night.
Recipes.arena = {
	half = Vector2.new(205, 205),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local A = DressingConfig.Arena
		local R, H, N = A.radius * scale, A.height * scale, A.segments
		local width = 2 * R * math.sin(math.pi / N) + 1.5
		local anims: { Anim } = {}
		local function ring(radius: number, y: number, size: Vector3, look: (number) -> string, inward: boolean?)
			for i = 0, N - 1 do
				local a = (i + 0.5) / N * math.pi * 2
				local outward = Vector3.new(math.cos(a), 0, math.sin(a))
				local p = point(frame, outward.X * radius, y, outward.Z * radius)
				local worldOut = frame:VectorToWorldSpace(outward)
				local target = if inward then p - worldOut else p + worldOut
				P:box(look(i), CFrame.lookAt(p, target), size)
			end
		end
		-- silhouette: wall, LED ribbon, masts with lamp banks
		ring(R, H / 2, Vector3.new(width, H, 5), function(): string
			return "Concrete"
		end)
		ring(R + 2.9, H - 5, Vector3.new(width, 2.4, 0.6), function(i: number): string
			return A.rimLooks[i % #A.rimLooks + 1]
		end)
		for k = 0, 3 do
			local a = (k + 0.5) * math.pi / 2
			local base = point(frame, math.cos(a) * (R + 12), 0, math.sin(a) * (R + 12))
			local mastH = A.mastHeight * scale
			P:vcyl("SteelDark", base, mastH, 4)
			local bank = base + Vector3.new(0, mastH + 4, 0)
			local item = P:box("FloodLamp", CFrame.lookAt(bank, point(frame, 0, 0, 0)), Vector3.new(26, 10, 2))
			if k % 2 == 0 then
				item.light = "StadiumFlood"
			end
		end
		-- name board on the Beltway side
		local board = P:box("Panel", frame * CFrame.new(0, H * 0.6, -(R + 4)), Vector3.new(76 * scale, 15 * scale, 1.2))
		board.gui = {
			face = Enum.NormalId.Front,
			kind = "board",
			text = "MERIDIAN ARENA",
			sub = "TONIGHT · METEORS vs HARBOR HAWKS",
			ink = Color3.fromRGB(240, 246, 255),
			back = Color3.fromRGB(18, 22, 40),
			font = "Michroma",
		}
		-- searchlights: beams along each base part's LookVector, spinning
		for k = 1, A.searchlights do
			local side = if k % 2 == 1 then -1 else 1
			local base = point(frame, side * (R * 0.55), 2, -(R + 26))
			local group = `search{k}`
			P.group = group
			local tilt = CFrame.Angles(math.rad(62), 0, 0)
			local item =
				P:box("SteelDark", CFrame.new(base) * CFrame.Angles(0, k * 1.7, 0) * tilt, Vector3.new(4, 4, 4))
			item.beam = { length = A.searchlightLength * scale, width = A.searchlightWidth }
			P.group = nil
			anims[#anims + 1] = {
				group = group,
				kind = "spin",
				pivot = CFrame.new(base) * UP_AXIS,
				rpm = A.searchlightRpm * side,
			}
		end
		-- detail: concourse glow band, roof canopy, seating rake, pitch
		P.near = true
		ring(R + 2.8, 12, Vector3.new(width * 0.8, 5, 0.4), function(): string
			return "WarmWindow"
		end)
		ring(R - 14, H + 1.5, Vector3.new(width + 0.5, 1.5, 32), function(): string
			return "SteelWhite"
		end)
		ring(R - 34, (H - 10) / 2, Vector3.new(width * 0.97, H - 10, 58), function(): string
			return "Seats"
		end, true)
		for _, item in P.items do
			if item.look == "Seats" then
				item.shape = Enum.PartType.Wedge
			end
		end
		P:vcyl("Grass", point(frame, 0, 0, 0), 0.6, 2 * (R - 60))
		P.near = false
		return anims
	end,
}

-- Skyneedle: a red-and-white banded broadcast tower on its own knoll, with a
-- lit observation pod, antenna mast and blinking obstruction beacons.
Recipes.tower = {
	half = Vector2.new(120, 120),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local T = DressingConfig.Tower
		local rise = T.knollRise
		local knollR = T.knollRadius
		P:ball("Grass", point(frame, 0, rise - knollR, 0), knollR * 2)
		local height = T.height * scale
		local sectionH = height / T.sections
		local base = rise - 2
		for k = 0, T.sections - 1 do
			local w = 26 - 17 * k / (T.sections - 1)
			local y = base + sectionH * (k + 0.5)
			P:box(
				if k % 2 == 0 then "AviationRed" else "AviationWhite",
				frame * CFrame.new(0, y, 0),
				Vector3.new(w, sectionH + 0.2, w)
			)
			if k % 2 == 1 then
				for _, side in { -1, 1 } do
					local beacon = P:ball("BeaconRed", point(frame, side * (w / 2 + 0.8), y + sectionH / 2 - 2, 0), 2)
					beacon.blink = "Beacon"
				end
			end
		end
		local top = base + height
		local podY = base + height * T.podAt
		P:vcyl("Glass", point(frame, 0, podY - 7, 0), 14, 48)
		P:vcyl("NeonCyan", point(frame, 0, podY + 7, 0), 2.4, 50)
		P:vcyl("SteelWhite", point(frame, 0, podY + 9.4, 0), 4, 42)
		P:vcyl("SteelWhite", point(frame, 0, top, 0), T.mastHeight * scale, 3)
		local tip = P:ball("BeaconRed", point(frame, 0, top + T.mastHeight * scale + 1.5, 0), 3)
		tip.blink = "Beacon"
		-- detail: windows ring in the pod, platforms, dishes, base hut, guy wires, uplights
		P.near = true
		P:vcyl("CoolWindow", point(frame, 0, podY - 3, 0), 4, 48.6)
		for _, y in { base + height * 0.3, base + height * 0.82 } do
			P:vcyl("SteelDark", point(frame, 0, y, 0), 1.2, 34)
		end
		for k = 0, 3 do
			local a = k * math.pi / 2
			local y = base + height * 0.45
			local p = point(frame, math.cos(a) * 12, y, math.sin(a) * 12)
			P:cyl(
				"SteelWhite",
				CFrame.lookAt(p, p + frame:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a))))
					* CFrame.Angles(0, math.pi / 2, 0),
				1.2,
				9
			)
		end
		P:box("ConcreteDark", frame * CFrame.new(0, base + 6, 30), Vector3.new(30, 12, 18))
		for k = 0, 2 do
			local a = k * math.pi * 2 / 3 + 0.4
			local anchor = point(frame, math.cos(a) * 95, rise - 10, math.sin(a) * 95)
			P:beamBetween("SteelDark", point(frame, 0, base + height * 0.7, 0), anchor, 0.4)
		end
		for _, side in { -1, 1 } do
			local fixture = P:box("SteelDark", frame * CFrame.new(side * 22, base + 1, -22), Vector3.new(2, 2, 2))
			fixture.light = "TowerUplight"
		end
		P.near = false
		return {}
	end,
}

-- Windward Ridge: a row of turbines facing the Beltway, rotors turning,
-- synchronised red tip beacons.
Recipes.windfarm = {
	half = Vector2.new(830, 90),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local W = DressingConfig.WindFarm
		local anims: { Anim } = {}
		local height, blade = W.height * scale, W.blade * scale
		for i = 1, W.turbines do
			local x = (i - (W.turbines + 1) / 2) * W.spacing
			local z = if i % 2 == 0 then 30 else -30
			local base = point(frame, x, 0, z)
			P:vcyl("SteelWhite", base, height, 8)
			P:box("SteelWhite", frame * CFrame.new(x, height + 3, z + 4), Vector3.new(8, 8, 22))
			local beacon = P:ball("BeaconRed", point(frame, x, height + 8, z + 10), 2)
			beacon.blink = "Beacon"
			local hub = frame * CFrame.new(x, height + 3, z - 9)
			local group = `rotor{i}`
			P.group = group
			P:ball("SteelWhite", hub.Position, 6)
			for k = 0, 2 do
				local theta = k * math.pi * 2 / 3 + i * 0.5
				local centre = hub * CFrame.new(math.sin(theta) * blade / 2, math.cos(theta) * blade / 2, -1)
				P:box("SteelWhite", centre * CFrame.Angles(0, 0, -theta), Vector3.new(3, blade, 0.9))
			end
			P.group = nil
			anims[#anims + 1] = {
				group = group,
				kind = "spin",
				pivot = hub * CFrame.Angles(0, math.pi / 2, 0),
				rpm = W.rpm,
			}
		end
		P.near = true
		P:box("ConcreteDark", frame * CFrame.new(0, 7, 60), Vector3.new(40, 14, 24))
		P.near = false
		return anims
	end,
}

-- Riverlight Wheel: an observation wheel on the river bank, neon rim in two
-- colours, slowly turning, gondolas staying level.
Recipes.wheel = {
	half = Vector2.new(18, 118),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local W = DressingConfig.Wheel
		local R = W.diameter * scale / 2
		local hubY = R + 14
		local hub = frame * CFrame.new(0, hubY, 0)
		for _, x in { -9, 9 } do
			for _, z in { -52, 52 } do
				P:beamBetween("SteelWhite", point(frame, x, 0, z), point(frame, x * 0.6, hubY, 0), 3)
			end
		end
		P:cyl("SteelDark", hub, 22, 5)
		P.group = "wheel"
		for i = 0, W.segments - 1 do
			local a0 = i / W.segments * math.pi * 2
			local a1 = (i + 1) / W.segments * math.pi * 2
			local p0 = (hub * CFrame.new(0, R * math.cos(a0), R * math.sin(a0))).Position
			local p1 = (hub * CFrame.new(0, R * math.cos(a1), R * math.sin(a1))).Position
			P:beamBetween(if i % 2 == 0 then "NeonCyan" else "NeonPink", p0, p1, 2.2)
		end
		P.near = true
		for k = 0, W.spokes - 1 do
			local a = k / W.spokes * math.pi
			local d = Vector3.new(0, math.cos(a), math.sin(a)) * R
			P:beamBetween("SteelWhite", hub:PointToWorldSpace(d), hub:PointToWorldSpace(-d), 0.8)
		end
		P.group = "gondolas"
		for k = 0, W.gondolas - 1 do
			local a = (k + 0.25) / W.gondolas * math.pi * 2
			P:box(
				"CoolWindow",
				CFrame.new((hub * CFrame.new(0, R * math.cos(a), R * math.sin(a))).Position) * (frame - frame.Position),
				Vector3.new(6, 6, 5)
			)
		end
		P.group = nil
		P:box("Concrete", frame * CFrame.new(0, 1, 0), Vector3.new(40, 2, 120))
		local sign = P:box("Panel", frame * CFrame.new(0, 7, -62), Vector3.new(30, 8, 1))
		sign.gui = {
			face = Enum.NormalId.Front,
			kind = "board",
			text = "RIVERLIGHT WHEEL",
			sub = "OPEN TILL MIDNIGHT",
			ink = Color3.fromRGB(230, 255, 250),
			back = Color3.fromRGB(10, 40, 50),
			font = "Bangers",
		}
		P.near = false
		local anims: { Anim } = {
			{ group = "wheel", kind = "spin", pivot = hub, rpm = W.rpm },
			{ group = "gondolas", kind = "orbit", pivot = hub, rpm = W.rpm },
		}
		return anims
	end,
}

return Recipes
