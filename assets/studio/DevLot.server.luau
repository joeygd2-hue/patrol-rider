--!nonstrict
--[[
	DevLot (Studio only, never shipped): the look target for the new spawn of the highway-only plan.
	One clean paved lot and two buildings, the police dealership and the garage. Nothing else.

	Pieces: assets/blender/spawn (delivered for the playtest by DevMeshTemplates as props.spawn).
	The player's car is put on the lot after deploy. Switch off: Workspace attribute DevLot = false.
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

if not RunService:IsStudio() or workspace:GetAttribute("DevLot") == false then
	return
end
workspace:SetAttribute("DevSpawn", "yard") -- DevExpressway leaves the car alone when this is set

local SITE = Vector3.new(-2300, 0, 14000)
local LINE = Color3.fromRGB(150, 150, 144)

local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 10)
local props = assets and assets:WaitForChild("props", 10)
local kit = props and props:WaitForChild("spawn", 30)
if not kit then
	warn("[DevLot] spawn meshes not found")
	return
end
local carTemplate = props:FindFirstChild("yardcar") or props:WaitForChild("yardcar", 3)

local root = Instance.new("Model")
root.Name = "DevLot"
local count = 0

local function part(name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color or Color3.new()
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = root
	count += 1
	return p
end

local function ghost(p)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	return p
end

local function mesh(name, cf, material, color, transparency)
	local src = kit:FindFirstChild(name)
	if not src then
		return nil
	end
	local p = src:Clone()
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color or Color3.new(1, 1, 1)
	p.Transparency = transparency or 0
	p.CFrame = cf * CFrame.new(src:GetAttribute("Centre") or Vector3.zero)
	p.Parent = root
	count += 1
	return p
end

local function text(size, cf, words, color, face, font)
	local board = ghost(part("Text", size, cf))
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Left
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Brightness = 1
	gui.MaxDistance = 1500
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = font or Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(236, 238, 240)
	label.Text = words
	label.Parent = gui
	return board
end

-- a strip of light shining straight down from under a ceiling
local function downlight(cf, size, brightness, range, color)
	local p = ghost(part("Downlight", size, cf))
	local l = Instance.new("SurfaceLight")
	l.Face = Enum.NormalId.Bottom
	l.Color = color or Color3.fromRGB(255, 248, 236)
	l.Brightness = brightness
	l.Range = range
	l.Angle = 150
	l.Shadows = false
	l.Parent = p
end

local function at(x, y, z)
	return CFrame.new(SITE + Vector3.new(x, y, z))
end
local FACE_SOUTH = CFrame.Angles(0, math.pi / 2, 0) -- a building's front (-X) toward +Z

local started = os.clock()

-- the lot: one plain slab of asphalt, a line where the bays would be, nothing else
part("Lot", Vector3.new(460, 1, 300), at(0, -0.2, 40), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
for k = -3, 3 do
	ghost(part("BayLine", Vector3.new(0.5, 0.06, 22), at(k * 14, 0.33, 64), LINE)).Transparency = 0
end

-- cars for the display pads, borrowed from props.yardcar when it is there
local function car(cf, paint, second)
	if not carTemplate then
		return
	end
	local function add(src, rel)
		local p = src:Clone()
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CFrame = cf * rel
		p.Parent = root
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
end

--------------------------------------------------------------------------
-- the police dealership: 150 wide, 72 deep, on the north side, glass to the lot
--------------------------------------------------------------------------
do
	local cf = at(-90, 0.3, -30) * FACE_SOUTH
	mesh("Dealership", cf, Enum.Material.SmoothPlastic)
	local glass = mesh("DealershipGlass", cf, Enum.Material.Glass, Color3.fromRGB(196, 216, 228), 0.6)
	if glass then
		glass.CastShadow = false
	end
	local lens = mesh("DealershipLens", cf, Enum.Material.Neon, Color3.fromRGB(150, 150, 150))
	if lens then
		lens.CastShadow = false
	end
	-- five ceiling strips (local x 8, 22, 36, 50, 63), 136 long, and the canopy
	for _, x in { 8, 22, 36, 50, 63 } do
		downlight(cf * CFrame.new(x, 19.6, 0), Vector3.new(1.2, 0.1, 136), 0.85, 26)
	end
	downlight(cf * CFrame.new(-4.3, 19.6, 0), Vector3.new(6, 0.1, 150), 0.7, 24)
	text(Vector3.new(0.1, 3.0, 96), cf * CFrame.new(-8.66, 20.4, 0), "MERIDIAN HIGHWAY PATROL   ·   FLEET SALES", Color3.fromRGB(236, 238, 240))
	-- collision: floor is the lot; walls and columns as boxes
	part("DealerBack", Vector3.new(1, 20, 150), cf * CFrame.new(71.5, 10, 0)).Transparency = 1
	for _, side in { -1, 1 } do
		part("DealerSide", Vector3.new(72, 20, 1), cf * CFrame.new(36, 10, side * 74.5)).Transparency = 1
		part("DealerFront", Vector3.new(0.6, 20, 62.5), cf * CFrame.new(0, 10, side * 43.75)).Transparency = 1
	end
	part("DealerRoof", Vector3.new(80, 2, 152), cf * CFrame.new(32, 21, 0)).Transparency = 1
	-- six cars on the pads: Blender (x, y, turn) -> here (x, -y), turned the other way
	local PADS = { { 17, -56, 24 }, { 17, -30, 24 }, { 17, 30, -24 }, { 17, 56, -24 }, { 46, -44, 12 }, { 46, 44, -12 } }
	local PAINTS = {
		{ Color3.fromRGB(14, 16, 20), Color3.fromRGB(232, 234, 236) }, { Color3.fromRGB(232, 234, 236) }, { Color3.fromRGB(18, 34, 78) },
		{ Color3.fromRGB(14, 16, 20) }, { Color3.fromRGB(120, 124, 130) }, { Color3.fromRGB(14, 16, 20), Color3.fromRGB(232, 234, 236) },
	}
	for i, pad in PADS do
		local pose = cf * CFrame.new(pad[1], 0.5, -pad[2]) * CFrame.Angles(0, math.rad(pad[3]) + math.pi / 2, 0)
		car(pose, PAINTS[i][1], PAINTS[i][2])
	end

	local pylon = at(-190, 0.3, 150) * FACE_SOUTH
	mesh("DealershipPylon", pylon, Enum.Material.SmoothPlastic)
	local pl = mesh("DealershipPylonLens", pylon, Enum.Material.Neon, Color3.fromRGB(150, 150, 150))
	if pl then
		pl.CastShadow = false
	end
	for _, side in { -1, 1 } do
		text(Vector3.new(0.1, 6, 8), pylon * CFrame.new(side * 1.16, 33, 0), "MHP", Color3.fromRGB(240, 242, 246), if side == -1 then Enum.NormalId.Left else Enum.NormalId.Right, Enum.Font.GothamBlack)
		text(Vector3.new(0.1, 2.2, 8), pylon * CFrame.new(side * 1.16, 28.6, 0), "FLEET SALES", Color3.fromRGB(200, 206, 216), if side == -1 then Enum.NormalId.Left else Enum.NormalId.Right)
	end
	part("PylonBox", Vector3.new(4.4, 40, 11), pylon * CFrame.new(0, 20, 0)).Transparency = 1
end

--------------------------------------------------------------------------
-- the garage: 120 wide, 84 deep, three open doors, a workshop inside
--------------------------------------------------------------------------
do
	local cf = at(105, 0.3, -30) * FACE_SOUTH
	mesh("Workshop", cf, Enum.Material.SmoothPlastic)
	local glass = mesh("WorkshopGlass", cf, Enum.Material.Glass, Color3.fromRGB(196, 216, 228), 0.6)
	if glass then
		glass.CastShadow = false
	end
	local lens = mesh("WorkshopLens", cf, Enum.Material.Neon, Color3.fromRGB(150, 150, 150))
	if lens then
		lens.CastShadow = false
	end
	-- two ceiling strips over each bay (door centres at local z 38, 0, -38)
	for _, z in { -38, 0, 38 } do
		for _, side in { -7, 7 } do
			downlight(cf * CFrame.new(40, 21.6, z + side), Vector3.new(66, 0.1, 1), 0.9, 28, Color3.fromRGB(240, 246, 255))
		end
	end
	text(Vector3.new(0.1, 2.0, 50), cf * CFrame.new(-0.14, 20.8, 0), "MHP   ·   SERVICE AND OUTFITTING", Color3.fromRGB(236, 238, 240))
	for i, z in { 38, 0, -38 } do
		text(Vector3.new(0.1, 2.6, 4), cf * CFrame.new(-0.14, 18.0, z), tostring(i), Color3.fromRGB(226, 184, 44), nil, Enum.Font.GothamBlack)
	end
	-- collision: back, sides, the four piers, the band over the doors, the roof
	part("ShopBack", Vector3.new(1, 22, 120), cf * CFrame.new(83.5, 11, 0)).Transparency = 1
	for _, side in { -1, 1 } do
		part("ShopSide", Vector3.new(84, 22, 1), cf * CFrame.new(42, 11, side * 59.5)).Transparency = 1
		part("ShopPier", Vector3.new(1, 16, 8), cf * CFrame.new(0.5, 8, side * 56)).Transparency = 1
		part("ShopPier", Vector3.new(1, 16, 10), cf * CFrame.new(0.5, 8, side * 19)).Transparency = 1
	end
	part("ShopBand", Vector3.new(1.2, 8, 120), cf * CFrame.new(0.5, 20, 0)).Transparency = 1
	part("ShopRoof", Vector3.new(86, 2, 122), cf * CFrame.new(42, 23, 0)).Transparency = 1
end

--------------------------------------------------------------------------
-- four flood masts from the road kit, so the lot is not black at night
--------------------------------------------------------------------------
do
	local roadkit = props:WaitForChild("roadkit", 30)
	local mastSrc = roadkit and roadkit:FindFirstChild("FloodMast")
	local lensSrc = roadkit and roadkit:FindFirstChild("FloodMastLens")
	local function mast(x, z, turn)
		if not mastSrc then
			return
		end
		local cf = at(x, 0.3, z) * CFrame.Angles(0, turn, 0)
		for _, src in { mastSrc, lensSrc } do
			if src then
				local p = src:Clone()
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Material = if src == lensSrc then Enum.Material.Neon else Enum.Material.Metal
				p.Color = if src == lensSrc then Color3.fromRGB(150, 152, 160) else Color3.new(1, 1, 1)
				p.CastShadow = src ~= lensSrc
				p.CFrame = cf * CFrame.new(src:GetAttribute("Centre") or Vector3.zero)
				p.Parent = root
				count += 1
			end
		end
		local origin = cf * CFrame.new(-0.9, 33, 0)
		local aim = ghost(part("FloodAim", Vector3.new(0.4, 0.4, 0.4), CFrame.lookAt(origin.Position, (origin * CFrame.new(-10, -7.8, 0)).Position)))
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Front
		l.Color = Color3.fromRGB(236, 240, 255)
		l.Brightness = 2.2
		l.Range = 110
		l.Angle = 100
		l.Shadows = false
		l.Parent = aim
	end
	-- a light reaches 120 studs at most, so the masts stand in a row 110 apart along the lot's road side,
	-- heads (local -X) toward the buildings; masts at the lot's corners left the middle black
	for _, x in { -165, -55, 55, 165 } do
		mast(x, 150, -math.pi / 2)
	end
	-- and a strip under each building's front throws light out over the apron
	for _, strip in { { -90, 150 }, { 105, 120 } } do
		local p = ghost(part("ApronLight", Vector3.new(strip[2], 0.2, 0.2), at(strip[1], 19.5, -21) * CFrame.Angles(math.rad(50), 0, 0)))
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Back
		l.Color = Color3.fromRGB(236, 240, 255)
		l.Brightness = 1.5
		l.Range = 60
		l.Angle = 110
		l.Shadows = false
		l.Parent = p
	end
end

root.Parent = workspace
print(string.format("[DevLot] spawn lot: %d parts, built in %.1f s (Studio-only look target)", count, os.clock() - started))

--------------------------------------------------------------------------
-- the player's car onto the lot after deploy
--------------------------------------------------------------------------
pcall(function()
	local VehicleService = require(game:GetService("ServerScriptService").Server.Services.VehicleService)
	VehicleService.validate = function() end
end)
local SPAWN = at(0, 3.4, 78) -- on the bay line, nose to the buildings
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
