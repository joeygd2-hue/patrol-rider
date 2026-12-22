--!strict
--[[
	HubYard — the lot beside the MHP fleet lot, east of the headquarters hub
	on Meridian Ave, dressed so the hub reads as a place (owner recording 2:
	"a car transporter, shipping containers, kiosks and boards"):

	  * a car transporter: navy tractor and a two-deck trailer carrying four
	    cars (non-colliding: the trailer itself is decoration);
	  * a two-high stack of shipping containers with a stencilled name;
	  * the PATROL SUPPLY kiosk with an awning, neon strip and stools;
	  * two notice boards on posts (recruiting, made-up sponsor);
	  * a sodium yard mast.

	Stays outside S's hub footprint: the yard is searched outside the HQ
	block grown by DressingConfig.clearance.hqMargin (S's drive-in bay and
	showcase turntable are inside it), near DressingConfig.hubYard.search.
]]

local Clearance = require(script.Parent.Clearance)
local Dressing = require(script.Parent.Dressing)
local Lots = require(script.Parent.Lots)
local Pieces = require(script.Parent.Pieces)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)

type Ctx = Dressing.Ctx
type Collector = Pieces.Collector

local HubYard = {}

local CFG = DressingConfig.hubYard

HubYard.placedAt = nil :: CFrame?

local function transporter(P: Collector, frame: CFrame)
	-- tractor (front at -Z)
	P:box("Rubber", frame * CFrame.new(0, 1.6, -27), Vector3.new(8.6, 3.2, 12))
	P:box("MhpNavy", frame * CFrame.new(0, 6.2, -29), Vector3.new(8.4, 7.4, 8))
	P:box("Glass", frame * CFrame.new(0, 7.6, -33.05), Vector3.new(7.6, 3, 0.2))
	P:box("SteelDark", frame * CFrame.new(0, 3.4, -21.5), Vector3.new(7.8, 2.4, 3))
	for _, x in { -3.6, 3.6 } do
		P:vcyl("Steel", (frame * CFrame.new(x, 4, -24.5)).Position, 8.6, 0.7)
	end
	-- trailer: chassis, two decks, rails and posts
	P:box("SteelDark", frame * CFrame.new(0, 2.4, 6), Vector3.new(8.4, 1.2, 44))
	P:box("Rubber", frame * CFrame.new(0, 1.4, 22), Vector3.new(8.6, 2.8, 8))
	P:box("SteelWhite", frame * CFrame.new(0, 10.2, 6), Vector3.new(8.4, 0.5, 44))
	for _, x in { -4, 4 } do
		P:box("SteelWhite", frame * CFrame.new(x, 11.2, 6), Vector3.new(0.3, 0.3, 44))
		for _, z in { -14, 0, 14, 26 } do
			P:box("SteelDark", frame * CFrame.new(x, 6.3, z), Vector3.new(0.5, 7.4, 0.5))
		end
	end
	-- four cars: two per deck (bodies that fit a 9 x 19 bay)
	local cars = { "coupe", "sedan", "hatchback", "compact" }
	for index, body in cars do
		local deckY = if index <= 2 then 3.0 else 10.45
		local z = if index % 2 == 1 then -4 else 15
		Lots.car(P, { body = body, color = index * 3 }, frame * CFrame.new(0, deckY, z), false)
	end
end

local function containers(P: Collector, frame: CFrame)
	local looks = { "ContainerBlue", "ContainerRust", "ContainerWhite", "ContainerGreen" }
	for tier = 0, 1 do
		for row = 0, 1 do
			local look = looks[tier * 2 + row + 1]
			local box =
				P:box(look, frame * CFrame.new(tier * 1.5, 4.3 + tier * 8.6, row * 8.4), Vector3.new(40, 8.5, 8))
			if tier == 1 and row == 0 then
				box.gui = {
					face = Enum.NormalId.Front,
					kind = "text",
					text = "MERIDIAN LINES",
					ink = Color3.fromRGB(230, 230, 222),
					font = "HighwayGothic",
				}
			end
		end
	end
end

local function kiosk(P: Collector, frame: CFrame)
	P:box("Concrete", frame * CFrame.new(0, 0.15, 0), Vector3.new(22, 0.3, 18))
	P:box("MhpNavy", frame * CFrame.new(0, 4.6, 2), Vector3.new(14, 8.6, 9))
	P:box("Glass", frame * CFrame.new(0, 4.4, -2.55), Vector3.new(10, 3.4, 0.2))
	P:box("SteelWhite", frame * CFrame.new(0, 2.6, -3.2), Vector3.new(12, 0.4, 1.6))
	P:wedge("SafetyYellow", frame * CFrame.new(0, 8.4, -4.2) * CFrame.Angles(0, math.pi, 0), Vector3.new(15, 1.6, 4.4))
	local sign = P:box("Panel", frame * CFrame.new(0, 10.6, -2.4), Vector3.new(13, 2.8, 0.4))
	sign.gui = {
		face = Enum.NormalId.Front,
		kind = "text",
		text = "PATROL SUPPLY",
		ink = Color3.fromRGB(255, 220, 120),
		font = "Michroma",
	}
	P:box("NeonBlue", frame * CFrame.new(0, 9.0, -2.7), Vector3.new(13, 0.3, 0.3))
	for _, x in { -4, 0, 4 } do
		P:vcyl("SteelDark", (frame * CFrame.new(x, 0, -5)).Position, 2.6, 1.2)
	end
end

local function board(P: Collector, frame: CFrame, brand: number)
	for _, x in { -6, 6 } do
		P:box("SteelDark", frame * CFrame.new(x, 5, 0.6), Vector3.new(0.6, 10, 0.6))
	end
	local panel = P:box("Panel", frame * CFrame.new(0, 9, 0), Vector3.new(16, 7, 0.5))
	panel.gui = { face = Enum.NormalId.Front, kind = "brand", brand = brand }
end

-- Finds the yard rectangle: outside the hub, nearest the configured spot.
function HubYard.place(ctx: Ctx): CFrame?
	local clearance = ctx.clearance
	local half = CFG.size / 2
	local hq = clearance.hqRect
	local hubCentre = Vector3.new((hq.minX + hq.maxX) / 2, 0, (hq.minZ + hq.maxZ) / 2)
	local function fits(x: number, z: number): CFrame?
		local centre = Vector3.new(x, 0, z)
		-- the yard's front (local -Z) faces the hub
		local frame = CFrame.lookAt(centre, Vector3.new(hubCentre.X, 0, hubCentre.Z))
		local snapped = CFrame.new(centre)
			* CFrame.Angles(0, math.round(select(2, frame:ToOrientation()) / (math.pi / 2)) * math.pi / 2, 0)
		if clearance:rectFree(snapped, half.X, half.Y, Clearance.LAND) then
			return snapped
		end
		return nil
	end
	local found = fits(CFG.search.X, CFG.search.Y)
	if found then
		return found
	end
	for radius = 30, CFG.nudge, 30 do
		local count = math.max(8, math.floor(2 * math.pi * radius / 30))
		for k = 0, count - 1 do
			local a = k / count * math.pi * 2
			local frame = fits(CFG.search.X + math.cos(a) * radius, CFG.search.Y + math.sin(a) * radius)
			if frame then
				return frame
			end
		end
	end
	return nil
end

-- Generator phase.
function HubYard.generate(ctx: Ctx)
	local frame = HubYard.place(ctx)
	HubYard.placedAt = frame
	if not frame then
		return
	end
	local half = CFG.size / 2
	local P = Pieces.new()
	P:box("Asphalt", frame * CFrame.new(0, 0.1, 0), Vector3.new(CFG.size.X, 0.2, CFG.size.Y))
	transporter(P, frame * CFrame.new(-half.X + 36, 0.2, 2) * CFrame.Angles(0, math.pi / 2, 0))
	containers(P, frame * CFrame.new(half.X - 24, 0.2, half.Y - 14))
	kiosk(P, frame * CFrame.new(8, 0.2, -half.Y + 12))
	board(P, frame * CFrame.new(-18, 0.2, -half.Y + 3), 11)
	board(P, frame * CFrame.new(30, 0.2, -half.Y + 3), 8)
	Lots.lamp(
		P,
		frame * CFrame.new(half.X - 4, 0.2, -half.Y + 4) * CFrame.Angles(0, math.pi, 0),
		30,
		"SodiumLamp",
		"YardSodium"
	)
	ctx:addAll("medium", "HubYard", P.items)
	ctx.clearance:claimRect(frame, half.X, half.Y)
end

return HubYard
