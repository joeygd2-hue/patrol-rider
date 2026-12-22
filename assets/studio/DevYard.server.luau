--!nonstrict
--[[
	DevYard (Studio only, never shipped): the spawn hub as a hand-laid look target. One lit motor-pool
	yard: a ribbed garage with three open bays, a glass fleet showroom, covered cars on show plinths,
	kerbed parking rows under tall masts, an entrance sign. Original layout and names; the kind of
	place, its scale and its light come from measuring the owner's reference recording.

	Pieces: assets/blender/roadkit (delivered for the playtest by DevMeshTemplates). The player's car
	is put into the yard after deploy. Switch off: Workspace attribute DevYard = false.
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

if not RunService:IsStudio() or workspace:GetAttribute("DevYard") == false then
	return
end
workspace:SetAttribute("DevSpawn", "yard") -- DevExpressway leaves the car alone when this is set

local SITE = Vector3.new(-2300, 0, 14000) -- on the test slice's ground plane, clear of the loop's towers
local SODIUM = Color3.fromRGB(255, 222, 96)
local ASPHALT = Color3.fromRGB(58, 58, 62)
local LINE = Color3.fromRGB(150, 150, 144) -- brighter than this and the lines bloom under the lamps
local IMG_ASPHALT = "rbxassetid://104917468421534"

local root = Instance.new("Model")
root.Name = "DevYard"
local count = 0

local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 10)
local props = assets and assets:WaitForChild("props", 10)
local kit = props and props:WaitForChild("roadkit", 30)
if not kit then
	warn("[DevYard] road kit meshes not found; the yard needs them")
	return
end

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	count += 1
	return p
end

local function ghost(p)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function mesh(parent, name, cf, length, material, color)
	local src = kit:FindFirstChild(name)
	if not src then
		return nil
	end
	local p = src:Clone()
	local centre = src:GetAttribute("Centre") or Vector3.zero
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color or Color3.new(1, 1, 1)
	if length then
		p.Size = Vector3.new(p.Size.X, p.Size.Y, length)
	end
	p.CFrame = cf * CFrame.new(centre)
	p.Parent = parent
	count += 1
	return p
end

local function text(parent, size, cf, words, color, face)
	local board = ghost(part(parent, "Text", size, cf, Color3.new(), Enum.Material.SmoothPlastic))
	board.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Brightness = 1
	gui.MaxDistance = 1500
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(236, 238, 240)
	label.Text = words
	label.Parent = gui
	return board
end

local function at(x, y, z)
	return CFrame.new(SITE + Vector3.new(x, y, z))
end
-- a wall frame: modules run along the wall, their street side (-X) faces `yaw`
local FACE_SOUTH = CFrame.Angles(0, math.pi / 2, 0)
local FACE_WEST = CFrame.identity
local FACE_EAST = CFrame.Angles(0, math.pi, 0)

local started = os.clock()

--------------------------------------------------------------------------
-- the lot: asphalt, kerbed rows, stalls, masts
--------------------------------------------------------------------------
local LOT_X, LOT_Z = 660, 440
do
	local lot = part(root, "Lot", Vector3.new(LOT_X, 1, LOT_Z), at(0, -0.2, 20), ASPHALT, Enum.Material.Asphalt)
	local grain = Instance.new("Texture")
	grain.Face = Enum.NormalId.Top
	grain.Texture = IMG_ASPHALT
	grain.StudsPerTileU = 24
	grain.StudsPerTileV = 24
	grain.Parent = lot
end

local function stallLines(z, dir)
	-- paired lines every 11 studs, 20 long, on the `dir` side of a kerb row
	for k = -22, 22 do
		local x = k * 11
		if math.abs(x) < 46 then
			continue -- the drive aisle through the rows
		end
		for _, dx in { -0.5, 0.5 } do
			ghost(part(root, "Stall", Vector3.new(0.9, 0.08, 20), at(x + dx * 1.6, 0.33, z + dir * 13.4), LINE))
		end
		ghost(part(root, "StallEnd", Vector3.new(2.5, 0.08, 0.9), at(x, 0.33, z + dir * 23.4), LINE))
	end
end

local ROWS = { 0, 110 }
for _, z in ROWS do
	for k = -10, 9 do
		local x = k * 25 + 12.5
		if math.abs(x) > 40 then
			mesh(root, "KerbIsland", at(x, 0.3, z) * CFrame.Angles(0, math.pi / 2, 0), nil, Enum.Material.Concrete)
			local curb = part(root, "KerbBox", Vector3.new(25, 0.7, 6), at(x, 0.65, z), Color3.new(), Enum.Material.Concrete)
			curb.Transparency = 1
			curb.CastShadow = false
		end
	end
	stallLines(z, -1)
	stallLines(z, 1)
end
-- dashed lane along the front of the buildings and up the middle aisle
for k = -12, 12 do
	ghost(part(root, "Dash", Vector3.new(10, 0.06, 0.5), at(k * 25, 0.33, -78), LINE))
end
for k = -2, 8 do
	ghost(part(root, "Dash", Vector3.new(0.5, 0.06, 10), at(0, 0.33, k * 25 - 30), LINE))
end

local function mast(x, z)
	local base = at(x, 0.3, z)
	mesh(root, "YardLamp", base, nil, Enum.Material.Metal)
	local lens = mesh(root, "YardLampLens", base, nil, Enum.Material.Neon, Color3.fromRGB(255, 226, 150))
	if lens then
		lens.CastShadow = false
	end
	for _, side in { -1, 1 } do
		local head = ghost(part(root, "MastLight", Vector3.new(1, 0.2, 1), base * CFrame.new(side * 3.4, 60.8, 0), Color3.new()))
		head.Transparency = 1
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Color = SODIUM
		l.Brightness = 1.0 -- a pool under each mast; the even light comes from the sheets below
		l.Range = 120 -- the engine's maximum
		l.Angle = 140
		l.Shadows = false
		l.Parent = head
	end
end
for _, z in ROWS do
	for _, x in { -262, -137, 137, 262 } do
		mast(x, z)
	end
end
for _, x in { -200, 0, 200 } do
	mast(x, 205)
end
for _, x in { -150, 150 } do
	mast(x, -70)
end
-- The even sodium wash of the reference lot: a light's reach ends at 120 studs, so tall masts alone
-- leave the middle black. Invisible sheets 46 studs up shine straight down over the lot (not over
-- the garage, whose own light is white).
for ix = -3, 3 do
	for _, z in { -55, 30, 115, 198 } do
		local sheet = ghost(part(root, "SkySheet", Vector3.new(92, 0.2, 82), at(ix * 94, 46, z), Color3.new()))
		sheet.Transparency = 1
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Color = SODIUM
		l.Brightness = 0.6 -- 0.42 left the asphalt too dark, 1.0 made a white car glow
		l.Range = 110
		l.Angle = 70
		l.Shadows = false
		l.Parent = sheet
	end
end
task.wait()

--------------------------------------------------------------------------
-- the garage: ribbed cladding, three open bays with copper returns
--------------------------------------------------------------------------
local G_Z, G_W, G_D, G_H = -100, 250, 90, 36 -- front wall plane, width, depth, height
do
	local front = at(0, 0.3, G_Z) * FACE_SOUTH
	local BAYS = { -75, 0, 75 }
	-- cladding between and above the portals (a module is 25 wide and 12 high; gaps are stretched to fit)
	local gaps = { { -125, -97 }, { -53, -22 }, { 22, 53 }, { 97, 125 } }
	for level = 0, 1 do
		for _, g in gaps do
			mesh(root, "Cladding", front * CFrame.new(0, level * 12, (g[1] + g[2]) / 2), g[2] - g[1], Enum.Material.Metal)
		end
	end
	for k = -5, 4 do
		mesh(root, "Cladding", front * CFrame.new(0, 24, k * 25 + 12.5), nil, Enum.Material.Metal)
	end
	for i, along in BAYS do
		local f = front * CFrame.new(0, 0, along)
		mesh(root, "BayPortal", f, nil, Enum.Material.Metal)
		local strip = mesh(root, "BayPortalLens", f, nil, Enum.Material.Neon, Color3.fromRGB(255, 236, 204))
		if strip then
			strip.CastShadow = false
		end
	end
	-- shell: floor, back and side walls, roof, parapet
	local inner = at(0, 0.3, G_Z - G_D / 2)
	part(root, "GarageFloor", Vector3.new(G_W, 0.5, G_D), inner * CFrame.new(0, 0.05, 0), Color3.fromRGB(84, 86, 92), Enum.Material.Concrete).Reflectance = 0.06
	part(root, "GarageBack", Vector3.new(G_W, G_H, 1.5), inner * CFrame.new(0, G_H / 2, -G_D / 2), Color3.fromRGB(74, 77, 84), Enum.Material.Metal)
	for _, side in { -1, 1 } do
		part(root, "GarageSide", Vector3.new(1.5, G_H, G_D), inner * CFrame.new(side * G_W / 2, G_H / 2, 0), Color3.fromRGB(30, 32, 36), Enum.Material.Metal)
		-- inner dividers between the bays
		local wall = part(root, "Divider", Vector3.new(1, 24, G_D - 30), inner * CFrame.new(side * 37.5, 12, -15), Color3.fromRGB(64, 66, 72), Enum.Material.Metal)
		wall.CastShadow = false
	end
	part(root, "GarageRoof", Vector3.new(G_W + 3, 1.5, G_D + 3), inner * CFrame.new(0, G_H + 0.75, 0), Color3.fromRGB(20, 21, 24), Enum.Material.Metal)
	-- ceiling: a grid of thin white lines, with the real light coming from three strips per bay
	for k = -9, 9 do
		ghost(part(root, "CeilingLine", Vector3.new(0.22, 0.22, G_D - 6), inner * CFrame.new(k * 12.5, G_H - 4, 0), Color3.fromRGB(240, 244, 255), Enum.Material.Neon))
	end
	for k = -3, 3 do
		ghost(part(root, "CeilingLine", Vector3.new(G_W - 6, 0.22, 0.22), inner * CFrame.new(0, G_H - 4, k * 12.5), Color3.fromRGB(240, 244, 255), Enum.Material.Neon))
	end
	local NAMES = { "PAINT & LIVERY", "OUTFITTING", "SERVICE" }
	for i, along in BAYS do
		local bay = inner * CFrame.new(along, 0, 0)
		for _, dz in { -22, 6, 30 } do
			local strip = ghost(part(root, "BayLight", Vector3.new(28, 0.3, 0.6), bay * CFrame.new(0, G_H - 4.4, dz), Color3.fromRGB(255, 246, 228), Enum.Material.Neon))
			local l = Instance.new("SurfaceLight")
			l.Face = Enum.NormalId.Bottom
			l.Color = Color3.fromRGB(240, 244, 255)
			l.Brightness = 1.6 -- 1.1 left the floor dim, 2.2 blew out a white car
			l.Range = 50
			l.Angle = 140
			l.Shadows = false
			l.Parent = strip
		end
		-- the floor ring: a thin cyan line and nothing else
		local R = 17
		for s = 0, 35 do
			local a = s / 36 * math.pi * 2
			local seg = ghost(part(root, "Ring", Vector3.new(2 * R * math.sin(math.pi / 36) + 0.05, 0.08, 0.45), bay * CFrame.new(math.cos(a) * R, 0.36, math.sin(a) * R + 8) * CFrame.Angles(0, -a + math.pi / 2, 0), Color3.fromRGB(60, 220, 255), Enum.Material.Neon))
			seg.Name = "Ring"
		end
		text(root, Vector3.new(34, 4.6, 0.2), bay * CFrame.new(0, 9.5, -10), NAMES[i], Color3.fromRGB(244, 246, 248), Enum.NormalId.Back)
		if i ~= 2 then
			mesh(root, "TwoPostLift", bay * CFrame.new(0, 0.3, -24), nil, Enum.Material.Metal)
		end
		-- tool chests and a bench along the back wall, as plain blocks in workshop colours
		for k = -2, 2 do
			local chest = part(root, "Chest", Vector3.new(7, 5, 3), bay * CFrame.new(k * 9, 2.8, -G_D / 2 + 3), if k % 2 == 0 then Color3.fromRGB(150, 26, 28) else Color3.fromRGB(40, 42, 46), Enum.Material.Metal)
			chest.CastShadow = false
		end
	end
	text(root, Vector3.new(120, 7, 0.2), at(0, G_H - 5.5, G_Z + 0.9), "MERIDIAN HIGHWAY PATROL   ·   MOTOR POOL", Color3.fromRGB(236, 238, 240), Enum.NormalId.Back)
	for _, x in { -128, -100, 100, 128 } do
		mesh(root, "Bollard", at(x, 0.3, G_Z + 6), nil, Enum.Material.Metal)
		part(root, "BollardBox", Vector3.new(1.2, 3.4, 1.2), at(x, 2, G_Z + 6), Color3.new(), Enum.Material.Metal).Transparency = 1
	end
end
task.wait()

--------------------------------------------------------------------------
-- cars: the kit has no car, so the yard borrows a body when one is delivered as props.yardcar
--------------------------------------------------------------------------
local carTemplate = props:FindFirstChild("yardcar") or props:WaitForChild("yardcar", 3)
local LAMPS = {
	TailL = Color3.fromRGB(120, 16, 14), TailR = Color3.fromRGB(120, 16, 14), BrakeL = Color3.fromRGB(96, 14, 14), BrakeR = Color3.fromRGB(96, 14, 14),
	HeadL = Color3.fromRGB(200, 204, 210), HeadR = Color3.fromRGB(200, 204, 210),
}
local function car(cf, paint, second)
	if not carTemplate then
		return
	end
	local model = Instance.new("Model")
	model.Name = "YardCar"
	local function add(src, rel)
		local p = src:Clone()
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = cf * rel
		p.Parent = model
		count += 1
		return p
	end
	for _, src in carTemplate:GetChildren() do
		if src:IsA("MeshPart") then
			local name = src.Name
			if name == "Body" or string.sub(name, 1, 5) == "Body_" then
				local p = add(src, src.CFrame)
				p.Color = if second and (name == "Body_door" or name == "Body_roof") then second else paint
				p.Reflectance = 0.12
			elseif name == "Glass" then
				local p = add(src, src.CFrame)
				p.Color = Color3.fromRGB(16, 20, 26)
				p.Transparency = 0.25
			elseif name == "Trim" then
				add(src, src.CFrame)
			elseif LAMPS[name] then
				add(src, src.CFrame).Color = LAMPS[name]
			elseif name == "Wheel" then
				for _, w in { "WheelFL", "WheelFR", "WheelRL", "WheelRR" } do
					local e = carTemplate:FindFirstChild(w)
					if e then
						add(src, CFrame.new(e.Position) * (if string.sub(w, 7, 7) == "L" then CFrame.Angles(0, math.pi, 0) else CFrame.identity))
					end
				end
			end
		end
	end
	local box = part(model, "Box", Vector3.new(6.8, 4.6, 18.4), cf * CFrame.new(0, 2.5, 0), Color3.new())
	box.Transparency = 1
	box.CastShadow = false
	model.Parent = root
end

--------------------------------------------------------------------------
-- show plinths with covered cars, east of the garage
--------------------------------------------------------------------------
do
	for i, x in { 172, 212, 252 } do
		local spot = at(x, 0.3, -58) * CFrame.Angles(0, math.rad(-24), 0)
		mesh(root, "DisplayPlinth", spot, nil, Enum.Material.SmoothPlastic, Color3.fromRGB(176, 176, 172))
		local deck = part(root, "PlinthBox", Vector3.new(14.6, 0.85, 26.6), spot * CFrame.new(0, 0.42, 0), Color3.new())
		deck.Transparency = 1
		deck.CastShadow = false
		local cloth = mesh(root, "CarCover", spot * CFrame.new(0, 0.85, 0), nil, Enum.Material.Fabric)
		if cloth then
			cloth.CastShadow = true
		end
	end
	text(root, Vector3.new(60, 4, 0.2), at(212, 14, -62) * CFrame.Angles(0, math.rad(-24), 0), "NEW UNITS   ·   REVEAL SOON", Color3.fromRGB(255, 96, 96), Enum.NormalId.Back)
end

--------------------------------------------------------------------------
-- the fleet showroom on the east edge: glass front facing the lot
--------------------------------------------------------------------------
do
	local S_X, S_W, S_D = 300, 150, 60
	local front = at(S_X, 0.3, 60) * FACE_WEST
	for k = -3, 2 do
		local f = front * CFrame.new(0, 0, k * 25 + 12.5)
		mesh(root, "Storefront", f, nil, Enum.Material.Metal)
		local glass = mesh(root, "StorefrontLens", f, nil, Enum.Material.Glass, Color3.fromRGB(190, 214, 226))
		if glass then
			glass.Transparency = 0.6
			glass.CastShadow = false
		end
	end
	local inner = at(S_X + S_D / 2, 0.3, 60)
	part(root, "ShowFloor", Vector3.new(S_D, 0.5, S_W), inner * CFrame.new(0, 0.05, 0), Color3.fromRGB(200, 200, 196), Enum.Material.SmoothPlastic).Reflectance = 0.1
	part(root, "ShowBack", Vector3.new(1, 16, S_W), inner * CFrame.new(S_D / 2, 8, 0), Color3.fromRGB(34, 36, 40))
	for _, side in { -1, 1 } do
		part(root, "ShowSide", Vector3.new(S_D, 16, 1), inner * CFrame.new(0, 8, side * S_W / 2), Color3.fromRGB(34, 36, 40))
	end
	part(root, "ShowRoof", Vector3.new(S_D + 2, 1.2, S_W + 2), inner * CFrame.new(0, 16.6, 0), Color3.fromRGB(22, 23, 26), Enum.Material.Metal)
	for k = -2, 2 do
		local strip = ghost(part(root, "ShowLight", Vector3.new(S_D - 10, 0.25, 0.6), inner * CFrame.new(0, 15.6, k * 28), Color3.fromRGB(244, 248, 255), Enum.Material.Neon))
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Color = Color3.fromRGB(240, 246, 255)
		l.Brightness = 1.2
		l.Range = 30
		l.Angle = 150
		l.Shadows = false
		l.Parent = strip
	end
	text(root, Vector3.new(60, 2.4, 0.2), at(S_X - 0.5, 14.8, 60) * CFrame.Angles(0, -math.pi / 2, 0), "MHP FLEET", Color3.fromRGB(236, 238, 240), Enum.NormalId.Back)
	local PAINTS = { Color3.fromRGB(232, 234, 236), Color3.fromRGB(16, 18, 22), Color3.fromRGB(22, 38, 72) }
	for i, z in { 15, 60, 105 } do
		car(at(S_X + 26, 0.55, z) * CFrame.Angles(0, math.rad(60), 0), PAINTS[i], if i == 1 then Color3.fromRGB(16, 18, 22) else nil)
	end
end
task.wait()

--------------------------------------------------------------------------
-- a long lit car park along the west edge, parked patrol cars, the gate
--------------------------------------------------------------------------
do
	local front = at(-318, 0.3, 30) * FACE_EAST
	for level = 0, 4 do
		for k = -5, 4 do
			local f = front * CFrame.new(0, level * 12, k * 25 + 12.5)
			mesh(root, "CarParkLevel", f, nil, Enum.Material.Concrete)
			local lens = mesh(root, "CarParkLens", f, nil, Enum.Material.Neon, Color3.fromRGB(232, 240, 255))
			if lens then
				lens.CastShadow = false
				if (k + level) % 2 == 0 then
					local l = Instance.new("PointLight")
					l.Color = Color3.fromRGB(226, 236, 255)
					l.Brightness = 1.3
					l.Range = 30
					l.Shadows = false
					l.Parent = lens
				end
			end
		end
	end
	part(root, "ParkBody", Vector3.new(50, 60, 250), at(-318 - 31.5, 30.3, 30), Color3.fromRGB(40, 41, 44), Enum.Material.Concrete).CastShadow = false
	part(root, "ParkRoof", Vector3.new(57, 1, 250), at(-318 - 28, 60.8, 30), Color3.fromRGB(120, 118, 112), Enum.Material.Concrete)

	local rng = Random.new(20261222)
	local FLEET = { Color3.fromRGB(232, 234, 236), Color3.fromRGB(16, 18, 22), Color3.fromRGB(150, 152, 156), Color3.fromRGB(22, 38, 72) }
	for _, z in ROWS do
		for _, dir in { -1, 1 } do
			for k = -22, 21 do
				local x = k * 11 + 5.5
				if math.abs(x) > 52 and rng:NextNumber() < 0.16 then
					local nose = if dir == -1 then 0 else math.pi
					car(at(x, 0.55, z + dir * 13.4) * CFrame.Angles(0, nose, 0), FLEET[rng:NextInteger(1, #FLEET)], if rng:NextNumber() < 0.5 then Color3.fromRGB(16, 18, 22) else nil)
				end
			end
		end
	end

	local gate = at(0, 0.3, 236) * FACE_SOUTH
	mesh(root, "GateArch", gate, nil, Enum.Material.Metal)
	local sign = mesh(root, "GateArchLens", gate, nil, Enum.Material.SmoothPlastic, Color3.fromRGB(18, 30, 62))
	if sign then
		sign.CastShadow = false
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 12
		gui.LightInfluence = 0
		gui.Brightness = 1
		gui.Parent = sign
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -30, 1, -14)
		label.Position = UDim2.fromOffset(15, 7)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(240, 242, 244)
		label.Text = "MERIDIAN HIGHWAY PATROL  ·  MOTOR POOL"
		label.Parent = gui
	end
	-- perimeter: the kit's concrete barrier, open at the gate
	local function run(x0, z0, x1, z1)
		local a, b = SITE + Vector3.new(x0, 0.3, z0), SITE + Vector3.new(x1, 0.3, z1)
		local n = math.max(1, math.round((b - a).Magnitude / 25))
		local step = (b - a) / n
		for k = 1, n do
			local mid = a + step * (k - 0.5)
			local cf = CFrame.lookAt(mid, mid + step)
			mesh(root, "Barrier", cf, step.Magnitude + 0.05, Enum.Material.Concrete, Color3.fromRGB(132, 129, 122))
			part(root, "BarrierBox", Vector3.new(2.4, 3.6, step.Magnitude), cf * CFrame.new(0, 1.8, 0), Color3.new(), Enum.Material.Concrete).Transparency = 1
		end
	end
	run(-LOT_X / 2 + 1.5, 238, -52, 238)
	run(52, 238, LOT_X / 2 - 1.5, 238)
	run(LOT_X / 2 - 1.5, 238, LOT_X / 2 - 1.5, 140)
	run(LOT_X / 2 - 1.5, -20, LOT_X / 2 - 1.5, -198)
	run(LOT_X / 2 - 1.5, -198, -LOT_X / 2 + 1.5, -198)
end

-- start-area pieces for the real staging pad: a patrol station, wheel stops, two low flood masts
do
	local hut = at(-262, 0.3, 172) * FACE_EAST
	mesh(root, "StationHut", hut, nil, Enum.Material.Concrete)
	local glass = mesh(root, "StationHutLens", hut, nil, Enum.Material.Neon, Color3.fromRGB(150, 150, 150))
	if glass then
		glass.CastShadow = false
		local spill = Instance.new("Attachment")
		spill.CFrame = CFrame.new(-6, 0, 0)
		spill.Parent = glass
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(255, 226, 180)
		l.Brightness = 0.9
		l.Range = 26
		l.Shadows = false
		l.Parent = spill
	end
	part(root, "HutBox", Vector3.new(24, 12, 40), hut * CFrame.new(12, 6, 0), Color3.new(), Enum.Material.Concrete).Transparency = 1
	text(root, Vector3.new(0.2, 1.0, 22), hut * CFrame.new(-0.2, 11.25, 0), "MHP   BELTWAY STATION", Color3.fromRGB(236, 238, 240), Enum.NormalId.Left)
	for _, z in { 140, 204 } do
		local mast = at(-240, 0.3, z) * FACE_EAST
		mesh(root, "FloodMast", mast, nil, Enum.Material.Metal)
		local lens = mesh(root, "FloodMastLens", mast, nil, Enum.Material.Neon, Color3.fromRGB(236, 240, 255))
		if lens then
			lens.CastShadow = false
		end
		-- one spotlight where the heads are, aimed the way they point: out and 38 degrees down
		local origin = mast * CFrame.new(-0.9, 33, 0)
		local aim = ghost(part(root, "FloodAim", Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(origin.Position, (origin * CFrame.new(-10, -7.8, 0)).Position), Color3.new()))
		aim.Transparency = 1
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Color = Color3.fromRGB(236, 240, 255)
		l.Brightness = 1.6
		l.Range = 110
		l.Angle = 100
		l.Shadows = false
		l.Parent = aim
	end
	for k = -22, 21 do
		local x = k * 11 + 5.5
		if math.abs(x) > 52 then
			mesh(root, "WheelStop", at(x, 0.3, 110 + 4.4) * CFrame.Angles(0, math.pi / 2, 0), nil, Enum.Material.Concrete)
		end
	end
end

-- kit display: an exit gore set out in the south-east corner, to judge the pieces at car height
do
	local line = at(210, 0.3, 190) * CFrame.Angles(0, math.pi / 2, 0) -- the row runs west to east
	for k = 0, 3 do
		mesh(root, "Barrier", line * CFrame.new(0, 0, -(31.25 + k * 25)), nil, Enum.Material.Concrete, Color3.fromRGB(132, 129, 122))
	end
	mesh(root, "BarrierEnd", line * CFrame.new(0, 0, -12.5), nil, Enum.Material.Concrete, Color3.fromRGB(132, 129, 122))
	mesh(root, "CrashCushion", line * CFrame.new(0, 0, 6), nil, Enum.Material.Metal)
	part(root, "CushionBox", Vector3.new(3.2, 3, 24), line * CFrame.new(0, 1.5, 6), Color3.new(), Enum.Material.Metal).Transparency = 1
	local sign = line * CFrame.new(0, 3.6, -26)
	mesh(root, "GoreSign", sign, nil, Enum.Material.Metal)
	local face = mesh(root, "GoreSignLens", sign, nil, Enum.Material.SmoothPlastic, Color3.fromRGB(8, 92, 58))
	if face then
		face.CastShadow = false
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0.25
		gui.Brightness = 1.3
		gui.Parent = face
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, -24, 1, -24)
		label.Position = UDim2.fromOffset(12, 12)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(240, 240, 236)
		label.Text = "EXIT\n3"
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(240, 240, 236)
		stroke.Thickness = 3
		stroke.Parent = label
	end
	mesh(root, "PhoneBox", at(250, 0.3, 215), nil, Enum.Material.Metal)
	mesh(root, "PhoneBoxLens", at(250, 0.3, 215), nil, Enum.Material.SmoothPlastic)
	mesh(root, "DrainCover", at(236, 0.33, 200), nil, Enum.Material.Metal)
end

root.Parent = workspace
print(string.format("[DevYard] spawn yard: %d parts, built in %.1f s (Studio-only look target)", count, os.clock() - started))

--------------------------------------------------------------------------
-- night, and the player's car into the yard after deploy
--------------------------------------------------------------------------
if workspace:GetAttribute("DebugClock") == nil then
	workspace:SetAttribute("DebugClock", 21)
end
pcall(function()
	local VehicleService = require(game:GetService("ServerScriptService").Server.Services.VehicleService)
	VehicleService.validate = function() end
end)
local SPAWN = at(0, 3.4, 52) -- in the middle aisle, nose to the garage
local vehicles = workspace:WaitForChild("Vehicles")
local function place(model)
	if not model:IsA("Model") or model:GetAttribute("OwnerUserId") == nil then
		return
	end
	task.wait(1.5)
	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))
	if owner then
		pcall(function()
			owner:RequestStreamAroundAsync(SPAWN.Position)
		end)
	end
	if model.Parent then
		model:PivotTo(SPAWN)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.AssemblyLinearVelocity = Vector3.zero
				d.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end
end
vehicles.ChildAdded:Connect(function(m)
	task.spawn(place, m)
end)
for _, m in vehicles:GetChildren() do
	task.spawn(place, m)
end
