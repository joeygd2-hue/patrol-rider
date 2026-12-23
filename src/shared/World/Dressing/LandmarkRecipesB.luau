--!strict
--[[
	LandmarkRecipesB (part 2) — Harborline Refinery, the Meridian Water
	Tower, the container ship MV Meridian Star and the Starloop Motor Inn
	roadside sign. Same contract as LandmarkRecipes.
]]

local LandmarkRecipes = require(script.Parent.LandmarkRecipes)
local Pieces = require(script.Parent.Pieces)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Collector = Pieces.Collector
type Anim = LandmarkRecipes.Anim
type Recipe = LandmarkRecipes.Recipe

local Recipes: { [string]: Recipe } = {}

local function point(frame: CFrame, x: number, y: number, z: number): Vector3
	return frame * Vector3.new(x, y, z)
end

local CONTAINERS =
	{ "ContainerRust", "ContainerBlue", "ContainerGreen", "ContainerWhite", "ContainerOrange", "ContainerGrey" }

-- Harborline Refinery: tank farm, distillation columns with lit platforms,
-- two flare stacks burning at night, a chimney with an obstruction light.
Recipes.refinery = {
	half = Vector2.new(210, 120),
	build = function(P: Collector, frame: CFrame, _scale: number): { Anim }
		local R = DressingConfig.Refinery
		for i = 0, R.tanks - 1 do
			local x = -150 + (i % 3) * 68
			local z = if i < 3 then -40 else 40
			P:vcyl("TankWhite", point(frame, x, 0, z), 26, 58)
		end
		local columnX = { 50, 85, 120 }
		local columnH = { 124, 104, 88 }
		for i = 1, R.columns do
			P:vcyl("SteelWhite", point(frame, columnX[i], 0, -30), columnH[i], 13)
		end
		local stacks = { Vector3.new(160, 0, 50), Vector3.new(190, 0, 80) }
		for i = 1, R.stacks do
			local s = stacks[i]
			local h = R.stackHeight - (i - 1) * 18
			P:vcyl("SteelDark", point(frame, s.X, 0, s.Z), h, 5)
			local flame = P:ball("Flame", point(frame, s.X, h + 4, s.Z), 8)
			flame.blink = "Flicker"
			flame.phase = i * 0.37
			if i == 1 then
				flame.light = "Flare"
			end
		end
		P:vcyl("ConcreteDark", point(frame, -30, 0, 70), 140, 10)
		local beacon = P:ball("BeaconRed", point(frame, -30, 141.5, 70), 2.5)
		beacon.blink = "Beacon"
		-- detail: tank bands, lit platforms, pipe racks, fire, yard lights
		P.near = true
		for i = 0, R.tanks - 1 do
			local x = -150 + (i % 3) * 68
			local z = if i < 3 then -40 else 40
			P:vcyl("TankBand", point(frame, x, 17, z), 3, 58.6)
		end
		for i = 1, R.columns do
			for k = 1, 3 do
				local y = columnH[i] * k / 4
				P:vcyl("SteelDark", point(frame, columnX[i], y, -30), 1, 20)
				P:vcyl("SodiumLamp", point(frame, columnX[i], y + 1, -30), 0.5, 15)
			end
		end
		for _, z in { -8, 0, 8 } do
			P:box("SteelDark", frame * CFrame.new(-10, 14 + z * 0.2, z), Vector3.new(230, 2.5, 2.5))
		end
		for _, x in { -90, -10, 70 } do
			P:box("SteelDark", frame * CFrame.new(x, 7, 0), Vector3.new(2, 14, 20))
		end
		for i = 1, R.stacks do
			local s = stacks[i]
			local h = R.stackHeight - (i - 1) * 18
			local fire = P:box("Invisible", frame * CFrame.new(s.X, h + 3, s.Z), Vector3.new(3, 3, 3))
			fire.fire = true
		end
		for _, x in { -200, 0 } do
			P:vcyl("SteelDark", point(frame, x, 0, -105), 40, 1.6)
			local head = P:box("SodiumLamp", frame * CFrame.new(x, 40.5, -105), Vector3.new(4, 1, 4))
			head.light = "YardSodium"
		end
		P.near = false
		return {}
	end,
}

-- Meridian Water Tower: an octagonal tank on four legs with the city's name,
-- a golden halo ring at night, uplights and a beacon.
Recipes.watertower = {
	half = Vector2.new(42, 42),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local W = DressingConfig.WaterTower
		local legH = W.legHeight * scale
		local r, h = W.tankRadius * scale, W.tankHeight * scale
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				P:beamBetween("SteelWhite", point(frame, x * 24, 0, z * 24), point(frame, x * 14, legH, z * 14), 2.6)
			end
		end
		local bottom = legH
		local inner = r * math.cos(math.pi / 8)
		local width = 2 * r * math.sin(math.pi / 8) + 0.4
		for i = 0, 7 do
			local a = -math.pi / 2 + i * math.pi / 4
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			local p = point(frame, out.X * inner, bottom + h / 2, out.Z * inner)
			local panel =
				P:box("SteelWhite", CFrame.lookAt(p, p + frame:VectorToWorldSpace(out)), Vector3.new(width, h, 1.2))
			if i == 0 or i == 4 then
				panel.gui = {
					face = Enum.NormalId.Front,
					kind = "text",
					text = W.word,
					ink = Color3.fromRGB(28, 52, 104),
					font = "HighwayGothic",
				}
			end
		end
		P:vcyl("SteelWhite", point(frame, 0, bottom - 1, 0), 2, r * 2)
		P:vcyl("SteelWhite", point(frame, 0, bottom + h, 0), 3, r * 2 + 2)
		P:vcyl("SteelWhite", point(frame, 0, bottom + h + 3, 0), 6, r)
		P:vcyl("NeonGold", point(frame, 0, bottom - 0.5, 0), 0.6, r * 2 + 7)
		local beacon = P:ball("BeaconRed", point(frame, 0, bottom + h + 10.5, 0), 2.5)
		beacon.blink = "Beacon"
		P.near = true
		for _, y in { legH * 0.35, legH * 0.7 } do
			local inset = 24 - 10 * y / legH
			for k = 0, 3 do
				local a = k * math.pi / 2
				local c = point(frame, math.cos(a) * inset, y, math.sin(a) * inset)
				local along = frame:VectorToWorldSpace(Vector3.new(-math.sin(a), 0, math.cos(a)))
				P:box("SteelWhite", CFrame.lookAt(c, c + along), Vector3.new(1.2, 1.2, inset * 2))
			end
		end
		P:vcyl("SteelWhite", point(frame, 0, 0, 0), legH, 6)
		P:vcyl("SteelDark", point(frame, 0, bottom - 2, 0), 0.8, r * 2 + 9)
		P:ball("SteelWhite", point(frame, 0, bottom + h + 7, 0), 5)
		for _, side in { -1, 1 } do
			local fixture = P:box("SteelDark", frame * CFrame.new(side * 30, 1, -30), Vector3.new(2, 2, 2))
			fixture.light = "TowerUplight"
		end
		P.near = false
		return {}
	end,
}

-- MV Meridian Star: a container ship moored in the river, stacked boxes in
-- the desaturated container palette, lit bridge and navigation lights.
Recipes.ship = {
	half = Vector2.new(23, 140),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local S = DressingConfig.Ship
		local L, B = S.length * scale, S.beam * scale
		local water = WorldConfig.Expressway.seaY
		local hullL = L - 40
		local deckY = water + 12
		P:box("HullNavy", frame * CFrame.new(0, water + 2, 20), Vector3.new(B, 20, hullL))
		P:wedge("HullNavy", frame * CFrame.new(0, water + 2, 20 - hullL / 2 - 20), Vector3.new(B - 2, 20, 40))
		P:box("HullRed", frame * CFrame.new(0, water - 2, 20), Vector3.new(B + 0.4, 4, hullL + 0.4))
		local superZ = 20 + hullL / 2 - 16
		P:box("SteelWhite", frame * CFrame.new(0, deckY + 17, superZ), Vector3.new(B - 8, 34, 22))
		for _, y in { 11, 23 } do
			P:box("WarmWindow", frame * CFrame.new(0, deckY + y, superZ), Vector3.new(B - 7.6, 2, 22.4))
		end
		P:box("HullRed", frame * CFrame.new(0, deckY + 42, superZ + 9), Vector3.new(10, 16, 10))
		local bays = S.containerBays
		local first = 20 - hullL / 2 + 22
		local pitch = (superZ - 14 - first) / bays
		for i = 0, bays - 1 do
			for _, side in { -1, 1 } do
				local tiers = 2 + (i * 7 + (if side > 0 then 3 else 0)) % 3
				local hgt = tiers * 8.5
				local look = CONTAINERS[(i * 5 + (if side > 0 then 2 else 0)) % #CONTAINERS + 1]
				P:box(
					look,
					frame * CFrame.new(side * B / 4, deckY + hgt / 2, first + pitch * (i + 0.5)),
					Vector3.new(B / 2 - 1.5, hgt, pitch - 2)
				)
			end
		end
		P:ball("NeonRed", point(frame, -B / 2 - 1, deckY + 30, superZ - 10), 1.6)
		P:ball("NeonGreen", point(frame, B / 2 + 1, deckY + 30, superZ - 10), 1.6)
		P:vcyl("SteelDark", point(frame, 0, deckY, 20 - hullL / 2 + 6), 26, 1)
		P:ball("WhiteLamp", point(frame, 0, deckY + 27, 20 - hullL / 2 + 6), 1.8)
		P.near = true
		P:box("SteelWhite", frame * CFrame.new(0, deckY + 32, superZ - 9), Vector3.new(B + 4, 3, 6))
		local deck = P:box("SteelDark", frame * CFrame.new(0, deckY + 34.5, superZ - 12), Vector3.new(3, 1, 3))
		deck.light = "ShipDeck"
		P.near = false
		return {}
	end,
}

-- Starloop Motor Inn: a 1960s-style roadside sign, neon arrow, starburst
-- and chasing bulbs, a blinking VACANCY bar.
Recipes.googie = {
	half = Vector2.new(30, 14),
	build = function(P: Collector, frame: CFrame, scale: number): { Anim }
		local G = DressingConfig.Googie
		local H = G.height * scale
		for _, x in { -7, 7 } do
			P:box("SteelDark", frame * CFrame.new(x, H / 2, 0), Vector3.new(2.4, H, 2.4))
		end
		local board = P:box("Panel", frame * CFrame.new(0, H * 0.66, 0), Vector3.new(38, 16, 3))
		board.gui = {
			face = Enum.NormalId.Front,
			kind = "board",
			text = G.word,
			sub = G.sub,
			ink = Color3.fromRGB(255, 246, 220),
			back = Color3.fromRGB(14, 70, 84),
			font = "Bangers",
		}
		local arrowY = H * 0.42
		P:box(
			"NeonPink",
			frame * CFrame.new(-4, arrowY, -2) * CFrame.Angles(0, 0, math.rad(-18)),
			Vector3.new(30, 3, 1.4)
		)
		for _, s in { -1, 1 } do
			P:box(
				"NeonPink",
				frame * CFrame.new(-21, arrowY + 3.2 + s * 3.6, -2) * CFrame.Angles(0, 0, math.rad(-18 + s * 45)),
				Vector3.new(10, 2.6, 1.4)
			)
		end
		local starY = H + 6
		P:ball("NeonGold", point(frame, 0, starY, 0), 6)
		for k = 0, 3 do
			P:box(
				"NeonGold",
				frame * CFrame.new(0, starY, 0) * CFrame.Angles(0, 0, k * math.pi / 4),
				Vector3.new(1, 16, 1)
			)
		end
		local vacancy = P:box("NeonRed", frame * CFrame.new(0, H * 0.5, -1.5), Vector3.new(16, 4, 1))
		vacancy.blink = "Vacancy"
		vacancy.gui =
			{ face = Enum.NormalId.Front, kind = "text", text = "VACANCY", ink = Color3.new(1, 1, 1), font = "Bangers" }
		P.near = true
		for k = 0, 7 do
			local t = (k + 0.5) / 8
			local bulb = P:ball("NeonGold", point(frame, -18 + 28 * t, arrowY + 3 - 9 * t * 0.3, -3), 1.2)
			bulb.blink = "Chase"
			bulb.phase = t
		end
		P.near = false
		return {}
	end,
}

for name, recipe in LandmarkRecipes do
	Recipes[name] = recipe
end

return Recipes
