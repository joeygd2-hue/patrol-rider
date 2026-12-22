--!strict
--[[
	CivilianBuilder — anchored, low-part traffic cars (ARCHITECTURE §6.2).

	Ten body types (Config/CivilianVehicles) x a twelve-colour palette, each
	<= 16 instances including the model and the plate text (12-13 parts). PrimaryPart `Body` is the only collidable part (the lower
	body / frame box, Traffic collision group); the model pivot is on the
	road surface at the footprint centre (Body.PivotOffset), LookVector
	forward. Lamp parts `Head`, `BrakeL`, `BrakeR`, `IndicatorL`,
	`IndicatorR` carry the same attributes as player-car lamps
	(Parts/Lamps). The rear plate is a SurfaceGui named `Plate`.

	`buildPolice` makes the AI backup unit: a black-and-white sedan with a
	two roof light modules L1/R1 (attributes as in Vehicle/Lightbar),
	tagged `EmergencyLights` for the lights controller.

	A delivered mesh `ReplicatedStorage.Assets.props.civ_<bodyId>` replaces
	the part body when valid (see `fromMesh`).
]]

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)
local CivilianVehicles = require(Shared.Config.CivilianVehicles)
local LightPatterns = require(Shared.Config.LightPatterns)
local Log = require(Shared.Core.Log)
local Lamps = require(script.Parent.Parts.Lamps)
local Labels = require(script.Parent.Parts.Labels)
local MeshBody = require(script.Parent.Parts.MeshBody)

type BodyType = CivilianVehicles.BodyType

local CivilianBuilder = {}

CivilianBuilder.bodyCount = #CivilianVehicles.bodies
CivilianBuilder.colorCount = #CivilianVehicles.colors
CivilianBuilder.MAX_PARTS = 16 -- ART brief
CivilianBuilder.MAX_INSTANCES = 16 -- ARCHITECTURE §9, model and plate text included
CivilianBuilder.EMERGENCY_TAG = "EmergencyLights"

local log = Log.scope("CivilianBuilder")
local warned: { [string]: boolean } = {}

local GLASS = Color3.fromRGB(18, 22, 28)
local TIRE = Color3.fromRGB(28, 28, 30)
local TRIM = Color3.fromRGB(34, 35, 38)
local CARGO = Color3.fromRGB(226, 226, 222)
local POLICE_BLACK = Color3.fromRGB(20, 21, 24)
local POLICE_WHITE = Color3.fromRGB(236, 238, 242)

local Smooth = Enum.Material.SmoothPlastic
local FLIP = CFrame.Angles(0, math.pi, 0)

local function bodyAt(index: number): BodyType
	local list = CivilianVehicles.bodies
	return list[(math.floor(index) - 1) % #list + 1]
end

local function colorAt(index: number): CivilianVehicles.CivColor
	local list = CivilianVehicles.colors
	return list[(math.floor(index) - 1) % #list + 1]
end

-- Class and colour words for dispatch text, plus the footprint in studs.
function CivilianBuilder.describe(
	bodyIndex: number,
	colorIndex: number
): {
	class: string,
	color: string,
	length: number,
	width: number,
	height: number,
	paint: Color3,
}
	local body = bodyAt(bodyIndex)
	local color = colorAt(colorIndex)
	return {
		class = body.class,
		color = color.name,
		length = body.length,
		width = body.width,
		height = body.height,
		paint = color.color,
	}
end

type Ctx = { model: Model, parts: number }

local function part(
	ctx: Ctx,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?,
	skin: string?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = size.X * size.Y * size.Z > 8
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CollisionGroup = GameConfig.CollisionGroups.Traffic
	if skin then
		p:SetAttribute("Skin", skin)
	end
	if material == Enum.Material.Glass then
		-- opaque dark glass on traffic: no overdraw, hides the empty cabin (note 17)
		p.Reflectance = 0.2
	end
	p.Parent = ctx.model
	ctx.parts += 1
	return p
end

-- Traffic lamps keep their lens colour and switch by material only (Neon on,
-- SmoothPlastic off), which is how TrafficController drives them; OffColor
-- is therefore the lens colour too.
local function lamp(ctx: Ctx, name: string, size: Vector3, cf: CFrame)
	local kind = Lamps.kindOf(name) :: string
	local p = part(ctx, name, size, cf, Lamps.looks[kind].on, Enum.Material.SmoothPlastic)
	Lamps.tag(p, kind)
	p.Color = Lamps.looks[kind].on
	p.Material = Enum.Material.SmoothPlastic
	p:SetAttribute("OffColor", Lamps.looks[kind].on)
	p:SetAttribute("OffMaterial", "SmoothPlastic")
end

-- The collidable PrimaryPart; pivot moved to the ground at the centre.
local function collider(ctx: Ctx, size: Vector3, y: number, color: Color3, skin: string?): Part
	local body = part(ctx, "Body", size, CFrame.new(0, y, 0), color, Smooth, nil, skin)
	body.CanCollide = true
	body.CanQuery = true
	body.CastShadow = true
	body.PivotOffset = CFrame.new(0, -y, 0)
	ctx.model.PrimaryPart = body
	return body
end

-- One cylinder per axle (both wheels), poking 0.1 past the narrower body.
local function axle(ctx: Ctx, name: string, b: BodyType, z: number)
	local r = b.wheelRadius
	part(
		ctx,
		"Axle" .. name,
		Vector3.new(b.width - 0.05, r * 2, r * 2),
		CFrame.new(0, r, z),
		TIRE,
		Enum.Material.Rubber,
		Enum.PartType.Cylinder
	)
end

-- Head strip, brakes and indicators at the front/rear faces at height y.
local function lights(ctx: Ctx, b: BodyType, frontZ: number, rearZ: number, headY: number, rearY: number)
	local W = b.width
	lamp(ctx, "Head", Vector3.new(W * 0.78, 0.22, 0.1), CFrame.new(0, headY, frontZ - 0.04))
	for _, s in { -1, 1 } do
		local side = if s < 0 then "L" else "R"
		lamp(ctx, "Brake" .. side, Vector3.new(0.75, 0.3, 0.1), CFrame.new(s * (W / 2 - 0.65), rearY, rearZ + 0.04))
		lamp(
			ctx,
			"Indicator" .. side,
			Vector3.new(0.26, 0.24, 0.34),
			CFrame.new(s * (W / 2 - 0.27), rearY - 0.45, rearZ - 0.12)
		)
	end
end

local function plate(bumper: BasePart, text: string)
	local gui = Labels.gui("Plate", Enum.NormalId.Back, text, Color3.fromRGB(24, 34, 80), 70)
	local label = gui:FindFirstChild("Text") :: TextLabel
	local pps = gui.PixelsPerStud
	label.Size = UDim2.fromOffset(1.3 * pps, 0.65 * pps)
	label.BackgroundColor3 = Color3.fromRGB(240, 240, 234)
	label.BackgroundTransparency = 0
	Labels.fit(label, Labels.PLATE_CHARS, 1.3, 0.65)
	gui.Parent = bumper
end

local function bumpers(ctx: Ctx, b: BodyType, front: boolean, plateText: string)
	local W, L = b.width, b.length
	local y = b.rideHeight + 0.3
	if front then
		part(ctx, "FrontBumper", Vector3.new(W - 0.2, 0.5, 0.3), CFrame.new(0, y, -L / 2 + 0.15), TRIM, Smooth)
	end
	local rear =
		part(ctx, "RearBumper", Vector3.new(W - 0.2, 0.75, 0.3), CFrame.new(0, y + 0.1, L / 2 - 0.15), TRIM, Smooth)
	plate(rear, plateText)
end

-- Passenger car: lower body, glass greenhouse with raked ends, roof.
local function car(ctx: Ctx, b: BodyType, paint: Color3, opts: { roof: Color3?, plate: boolean }, plateText: string)
	local L, W, H, ride = b.length, b.width, b.height, b.rideHeight
	local belt = b.belt * H
	local roofT = 0.18
	local gh = H - roofT - belt
	local gw = W * 0.86
	local hatch = b.deck < 0.08
	local wsBase = -L / 2 + b.hood * L
	local rgBase = L / 2 - b.deck * L
	local run, rearRun = 1.5 * gh, if hatch then 0.35 * gh else 1.1 * gh
	local roofLen = rgBase - wsBase - run - rearRun
	if roofLen < 1.2 then
		local scale = math.max(rgBase - wsBase - 1.2, 0.4) / (run + rearRun)
		run *= scale
		rearRun *= scale
	end
	local wsTop, rgTop = wsBase + run, rgBase - rearRun
	collider(ctx, Vector3.new(W - 0.3, belt - ride, L - 0.3), (ride + belt) / 2, paint, "paint")
	local y = belt + gh / 2
	part(
		ctx,
		"Windscreen",
		Vector3.new(gw, gh, run),
		CFrame.new(0, y, (wsBase + wsTop) / 2),
		GLASS,
		Enum.Material.Glass,
		Enum.PartType.Wedge
	)
	part(
		ctx,
		"Cabin",
		Vector3.new(gw, gh, rgTop - wsTop),
		CFrame.new(0, y, (wsTop + rgTop) / 2),
		GLASS,
		Enum.Material.Glass
	)
	part(
		ctx,
		"RearGlass",
		Vector3.new(gw, gh, rearRun),
		CFrame.new(0, y, (rgTop + rgBase) / 2) * FLIP,
		GLASS,
		Enum.Material.Glass,
		Enum.PartType.Wedge
	)
	part(
		ctx,
		"Roof",
		Vector3.new(gw + 0.06, roofT, rgTop - wsTop + 0.1),
		CFrame.new(0, H - roofT / 2, (wsTop + rgTop) / 2),
		opts.roof or paint,
		Smooth,
		nil,
		"paint"
	)
	axle(ctx, "F", b, -b.wheelbase / 2)
	axle(ctx, "R", b, b.wheelbase / 2)
	lights(ctx, b, -(L - 0.3) / 2, (L - 0.3) / 2, belt - 0.3, belt - 0.3)
	if opts.plate then
		bumpers(ctx, b, false, plateText)
	end
end

local function pickup(ctx: Ctx, b: BodyType, paint: Color3, plateText: string)
	local L, W, H, ride = b.length, b.width, b.height, b.rideHeight
	local belt = b.belt * H
	local gh = H - 0.18 - belt
	local wsBase = -L / 2 + b.hood * L
	local run = 1.1 * gh
	local cabEnd = L / 2 - b.deck * L
	collider(ctx, Vector3.new(W - 0.3, belt - ride, L - 0.3), (ride + belt) / 2, paint, "paint")
	local y = belt + gh / 2
	part(
		ctx,
		"Windscreen",
		Vector3.new(W * 0.86, gh, run),
		CFrame.new(0, y, wsBase + run / 2),
		GLASS,
		Enum.Material.Glass,
		Enum.PartType.Wedge
	)
	part(
		ctx,
		"Cabin",
		Vector3.new(W * 0.86, gh, cabEnd - wsBase - run),
		CFrame.new(0, y, (wsBase + run + cabEnd) / 2),
		GLASS,
		Enum.Material.Glass
	)
	part(
		ctx,
		"Roof",
		Vector3.new(W * 0.88, 0.18, cabEnd - wsBase - run + 0.1),
		CFrame.new(0, H - 0.09, (wsBase + run + cabEnd) / 2),
		paint,
		Smooth,
		nil,
		"paint"
	)
	local bedLen = L / 2 - 0.5 - cabEnd
	part(
		ctx,
		"BedLiner",
		Vector3.new(W - 0.9, 0.06, bedLen),
		CFrame.new(0, belt + 0.01, cabEnd + 0.2 + bedLen / 2),
		TRIM,
		Enum.Material.DiamondPlate
	)
	axle(ctx, "F", b, -b.wheelbase / 2)
	axle(ctx, "R", b, b.wheelbase / 2)
	lights(ctx, b, -(L - 0.3) / 2, (L - 0.3) / 2, belt - 0.35, belt - 0.35)
	bumpers(ctx, b, false, plateText)
end

local function van(ctx: Ctx, b: BodyType, paint: Color3, plateText: string)
	local L, W, H, ride = b.length, b.width, b.height, b.rideHeight
	local belt = b.belt * H
	local wsBase = -L / 2 + b.hood * L
	local run = 0.55 * (H - belt)
	collider(ctx, Vector3.new(W - 0.3, belt - ride, L - 0.3), (ride + belt) / 2, paint, "paint")
	local upperLen = L / 2 - 0.15 - (wsBase + run)
	part(
		ctx,
		"Upper",
		Vector3.new(W - 0.3, H - belt, upperLen),
		CFrame.new(0, (belt + H) / 2, wsBase + run + upperLen / 2),
		paint,
		Smooth,
		nil,
		"paint"
	)
	part(
		ctx,
		"Windscreen",
		Vector3.new(W - 0.4, H - belt - 0.1, run),
		CFrame.new(0, belt + (H - belt - 0.1) / 2, wsBase + run / 2),
		GLASS,
		Enum.Material.Glass,
		Enum.PartType.Wedge
	)
	local bandH = (H - belt) * 0.5
	part(
		ctx,
		"Windows",
		Vector3.new(W - 0.24, bandH, upperLen * 0.42),
		CFrame.new(0, belt + 0.25 + bandH / 2, wsBase + run + upperLen * 0.23),
		GLASS,
		Enum.Material.Glass
	)
	axle(ctx, "F", b, -b.wheelbase / 2)
	axle(ctx, "R", b, b.wheelbase / 2)
	lights(ctx, b, -(L - 0.3) / 2, (L - 0.3) / 2, belt - 0.35, belt - 0.35)
	bumpers(ctx, b, true, plateText)
end

local function truck(ctx: Ctx, b: BodyType, paint: Color3, plateText: string)
	local L, W, H, ride = b.length, b.width, b.height, b.rideHeight
	local frameTop = ride + 2.6
	local cabLen = 6.5
	local front = -L / 2 + 0.2
	collider(ctx, Vector3.new(W - 0.4, frameTop - ride, L - 0.4), (ride + frameTop) / 2, TRIM, "trim")
	local cabH = H * 0.72 - frameTop
	part(
		ctx,
		"Cab",
		Vector3.new(W - 0.3, cabH, cabLen),
		CFrame.new(0, frameTop + cabH / 2, front + cabLen / 2),
		paint,
		Smooth,
		nil,
		"paint"
	)
	part(
		ctx,
		"CabGlass",
		Vector3.new(W - 0.6, cabH * 0.45, 0.2),
		CFrame.new(0, frameTop + cabH * 0.68, front - 0.02),
		GLASS,
		Enum.Material.Glass
	)
	local boxLen = L / 2 - 0.2 - (front + cabLen + 0.4)
	part(
		ctx,
		"Box",
		Vector3.new(W, H - frameTop, boxLen),
		CFrame.new(0, (frameTop + H) / 2, L / 2 - 0.2 - boxLen / 2),
		CARGO,
		Smooth,
		nil,
		"cargo"
	)
	axle(ctx, "F", b, -b.wheelbase / 2)
	axle(ctx, "R", b, b.wheelbase / 2)
	lights(ctx, b, front, L / 2 - 0.2, frameTop + 0.5, frameTop - 0.4)
	bumpers(ctx, b, true, plateText)
end

local function bus(ctx: Ctx, b: BodyType, paint: Color3, plateText: string)
	local L, W, H, ride = b.length, b.width, b.height, b.rideHeight
	local belt = b.belt * H
	local winH = (H - belt) * 0.6
	collider(ctx, Vector3.new(W, belt - ride, L - 0.4), (ride + belt) / 2, paint, "paint")
	part(
		ctx,
		"Windows",
		Vector3.new(W - 0.1, winH, L - 1.4),
		CFrame.new(0, belt + winH / 2, 0.3),
		GLASS,
		Enum.Material.Glass
	)
	part(
		ctx,
		"Upper",
		Vector3.new(W, H - belt - winH, L - 0.4),
		CFrame.new(0, (belt + winH + H) / 2, 0),
		paint,
		Smooth,
		nil,
		"paint"
	)
	part(
		ctx,
		"Windscreen",
		Vector3.new(W - 0.3, winH + 0.6, 0.6),
		CFrame.new(0, belt + winH / 2 - 0.2, -L / 2 + 0.5),
		GLASS,
		Enum.Material.Glass
	)
	part(
		ctx,
		"Stripe",
		Vector3.new(W + 0.04, 0.5, L - 1.0),
		CFrame.new(0, belt - 0.5, 0),
		Color3.fromRGB(236, 238, 242),
		Smooth
	)
	axle(ctx, "F", b, -b.wheelbase / 2)
	axle(ctx, "R", b, b.wheelbase / 2)
	lights(ctx, b, -(L - 0.4) / 2, (L - 0.4) / 2, belt - 0.9, belt - 0.9)
	bumpers(ctx, b, false, plateText)
end

local function semi(ctx: Ctx, b: BodyType, paint: Color3, plateText: string)
	local L, W, H, ride = b.length, b.width, b.height, b.rideHeight
	local frameTop = ride + 2.4
	local front = -L / 2
	-- cab-over tractor (no separate hood) keeps the semi inside 16 instances
	local cabLen = 7.5
	collider(ctx, Vector3.new(W - 0.6, frameTop - ride, L - 0.4), (ride + frameTop) / 2, TRIM, "trim")
	local cabH = H * 0.7 - frameTop
	local cabZ = front + 0.2 + cabLen / 2
	part(
		ctx,
		"Cab",
		Vector3.new(W - 0.6, cabH, cabLen),
		CFrame.new(0, frameTop + cabH / 2, cabZ),
		paint,
		Smooth,
		nil,
		"paint"
	)
	part(
		ctx,
		"CabGlass",
		Vector3.new(W - 1.0, cabH * 0.35, 0.2),
		CFrame.new(0, frameTop + cabH * 0.7, cabZ - cabLen / 2 - 0.05),
		GLASS,
		Enum.Material.Glass
	)
	local trailerStart = cabZ + cabLen / 2 + 1.0
	local trailerLen = L / 2 - 0.2 - trailerStart
	part(
		ctx,
		"Trailer",
		Vector3.new(W, H - frameTop - 0.4, trailerLen),
		CFrame.new(0, (frameTop + 0.4 + H) / 2, trailerStart + trailerLen / 2),
		CARGO,
		Smooth,
		nil,
		"cargo"
	)
	axle(ctx, "F", b, front + 2.6)
	axle(ctx, "D", b, cabZ + cabLen / 2 + 0.5)
	axle(ctx, "T", b, L / 2 - 5)
	lights(ctx, b, front - 0.05, L / 2 - 0.2, frameTop + 0.2, frameTop - 0.2)
	bumpers(ctx, b, false, plateText)
end

type Recipe = (ctx: Ctx, b: BodyType, paint: Color3, plateText: string) -> ()

local RECIPES: { [string]: Recipe } = {
	car = function(ctx: Ctx, b: BodyType, paint: Color3, plateText: string)
		car(ctx, b, paint, { plate = true }, plateText)
	end,
	pickup = pickup,
	van = van,
	truck = truck,
	bus = bus,
	semi = semi,
}

local function newModel(name: string): Ctx
	local model = Instance.new("Model")
	model.Name = name
	return { model = model, parts = 0 }
end

-- Mesh civilian: validates and clones `Assets.props.civ_<id>`; nil when absent or invalid.
local function fromMesh(b: BodyType, color: Color3, plateText: string): Model?
	local template = MeshBody.find("props", "civ_" .. b.id)
	if not template then
		return nil
	end
	local problems: { string } = {}
	local shell = template:FindFirstChild("Body", true)
	if not template:IsA("Model") then
		table.insert(problems, "not a Model")
	elseif not shell or not shell:IsA("BasePart") then
		table.insert(problems, "missing BasePart 'Body'")
	end
	local parts: { BasePart } = {}
	local minV = Vector3.new(math.huge, math.huge, math.huge)
	local maxV = Vector3.new(-math.huge, -math.huge, -math.huge)
	if #problems == 0 then
		for _, d in template:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				local p, half = d.CFrame.Position, d.Size / 2
				local lo, hi = p - half, p + half
				minV = Vector3.new(math.min(minV.X, lo.X), math.min(minV.Y, lo.Y), math.min(minV.Z, lo.Z))
				maxV = Vector3.new(math.max(maxV.X, hi.X), math.max(maxV.Y, hi.Y), math.max(maxV.Z, hi.Z))
			end
		end
		-- model + parts + our collider (+ plate gui and label) within the budget
		local hasPlate = template:FindFirstChild("Plate", true) ~= nil
		local maxParts = CivilianBuilder.MAX_INSTANCES - 2 - (if hasPlate then 2 else 0)
		if #parts > maxParts then
			table.insert(problems, string.format("%d parts (max %d)", #parts, maxParts))
		end
		local size = maxV - minV
		if math.abs(size.Z - b.length) > b.length * 0.05 + 0.15 then
			table.insert(problems, string.format("length %.2f, expected %.2f", size.Z, b.length))
		end
		if math.abs(size.X - b.width) > b.width * 0.05 + 0.15 then
			table.insert(problems, string.format("width %.2f, expected %.2f", size.X, b.width))
		end
	end
	if #problems > 0 then
		if not warned[b.id] then
			warned[b.id] = true
			log.warn("civ_%s mesh is invalid, using the part-built body: %s", b.id, table.concat(problems, "; "))
		end
		return nil
	end
	local ground = CFrame.new((minV.X + maxV.X) / 2, minV.Y, (minV.Z + maxV.Z) / 2):Inverse()
	local ctx = newModel("Civilian")
	for _, source in parts do
		local copy = source:Clone()
		for _, child in copy:GetChildren() do
			if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
				child:Destroy()
			end
		end
		copy.CFrame = ground * source.CFrame
		copy.Anchored = true
		copy.CanCollide = false
		copy.CanQuery = false
		copy.CanTouch = false
		if copy.Name == "Body" then
			copy.Name = "Shell"
			copy.Color = color
			copy:SetAttribute("Skin", "paint")
		end
		local kind = Lamps.kindOf(copy.Name)
		if kind then
			Lamps.tag(copy, kind)
		end
		copy.Parent = ctx.model
		if copy.Name == "Plate" then
			plate(copy, plateText)
		end
	end
	local body = collider(
		ctx,
		Vector3.new(b.width - 0.3, b.height * 0.5, b.length - 0.3),
		b.height * 0.25 + b.rideHeight * 0.5,
		color
	)
	body.Transparency = 1
	return ctx.model
end

-- Anchored, low-part-count civilian car. PrimaryPart "Body"; the model pivot
-- sits on the road surface at the car's centre, LookVector = forward.
function CivilianBuilder.build(bodyIndex: number, colorIndex: number, plate_: string?): Model
	local b = bodyAt(bodyIndex)
	local entry = colorAt(colorIndex)
	local plateText = plate_ or ""
	local model = fromMesh(b, entry.color, plateText)
	if not model then
		local ctx = newModel("Civilian")
		local recipe: Recipe = RECIPES[b.kind] or RECIPES.car
		recipe(ctx, b, entry.color, plateText)
		model = ctx.model
	end
	local m = model :: Model
	m:SetAttribute("CivBody", b.id)
	m:SetAttribute("CivColor", entry.name)
	return m
end

-- AI police backup unit: black-and-white sedan with two roof light modules
-- (L1, R1; attributes as Vehicle/Lightbar), no plate. Never yields.
function CivilianBuilder.buildPolice(_plate: string?): Model
	local b = bodyAt(CivilianVehicles.indexOf("sedan") or 1)
	local ctx = newModel("PoliceUnit")
	car(ctx, b, POLICE_BLACK, { roof = POLICE_WHITE, plate = false }, "")
	local belt = b.belt * b.height
	local doorLen = b.wheelbase - b.wheelRadius * 2 - 0.8
	part(
		ctx,
		"Doors",
		Vector3.new(b.width - 0.26, (belt - b.rideHeight) * 0.7, doorLen),
		CFrame.new(0, belt - (belt - b.rideHeight) * 0.35, 0),
		POLICE_WHITE,
		Smooth,
		nil,
		"paint"
	)
	local roofZ = -b.length / 2 + b.hood * b.length + 1.5 * (b.height - 0.18 - belt) + 0.9
	for _, s in { -1, 1 } do
		local side = if s < 0 then "L" else "R"
		local colorName = LightPatterns.colorFor(LightPatterns.DEFAULT_SCHEME, side)
		local look = LightPatterns.colors[colorName]
		-- modules sit directly in the model (no container) to stay inside 16 instances
		local module = part(
			ctx,
			side .. "1",
			Vector3.new(1.5, 0.22, 0.5),
			CFrame.new(s * 0.8, b.height + 0.11, roofZ),
			look.off,
			Enum.Material.Glass
		)
		module.Transparency = 0.05
		module:SetAttribute("Skin", "light")
		module:SetAttribute("Group", "primary")
		module:SetAttribute("Side", side)
		module:SetAttribute("Index", 1)
		module:SetAttribute("Pos", side)
		module:SetAttribute("Color", colorName)
		module:SetAttribute("OnColor", look.on)
		module:SetAttribute("OffColor", look.off)
	end
	ctx.model:SetAttribute("LightPattern", "standard")
	ctx.model:SetAttribute("LightScheme", LightPatterns.DEFAULT_SCHEME)
	ctx.model:SetAttribute("CivBody", "police")
	ctx.model:SetAttribute("CivColor", "black and white")
	ctx.model:AddTag(CivilianBuilder.EMERGENCY_TAG)
	return ctx.model
end

return CivilianBuilder
