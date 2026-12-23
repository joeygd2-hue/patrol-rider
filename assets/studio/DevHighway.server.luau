--!nonstrict
--[[
	DevHighway (Studio only, never shipped): a short test stretch for the highway pieces of the
	highway-only plan, to judge them against the car in the engine.

	  * 600 studs of raised bay road, 60 wide between the walls, deck 40 up: DeckEdge both sides on
	    PierSingle every 100, WallLamp every 100 on alternate sides, one SignBridge, a RampNose
	  * a tunnel stub on the ground beside it: TunnelPortal, six modules of TunnelTile and TunnelCeiling
	  * one BridgeTower with a piece of deck

	Pieces: assets/blender/highway (delivered by DevMeshTemplates as props.highway).
	Switch off: Workspace attribute DevHighway = false.
]]
local RunService = game:GetService("RunService")

if not RunService:IsStudio() or workspace:GetAttribute("DevHighway") == false then
	return
end

local SITE = Vector3.new(-3400, 0, 14000)
local LINE = Color3.fromRGB(196, 196, 190)
local SODIUM = Color3.fromRGB(255, 218, 106)

local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 10)
local props = assets and assets:WaitForChild("props", 10)
local kit = props and props:WaitForChild("highway", 30)
if not kit then
	warn("[DevHighway] highway meshes not found")
	return
end

local root = Instance.new("Model")
root.Name = "DevHighway"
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

local function ghost(p, visible)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = if visible then 0 else 1
	return p
end

local function mesh(name, cf, material, color, height)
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
	p.Material = material or Enum.Material.Concrete
	-- Concrete with a white tint comes out sand-coloured in the engine; this cool tint reads as grey concrete
	p.Color = color or (if p.Material == Enum.Material.Concrete then Color3.fromRGB(196, 204, 218) else Color3.new(1, 1, 1))
	if height then -- stretch in height, keeping the top where it is
		local top = centre.Y + p.Size.Y / 2
		p.Size = Vector3.new(p.Size.X, height, p.Size.Z)
		centre = Vector3.new(centre.X, top - height / 2, centre.Z)
	end
	p.CFrame = cf * CFrame.new(centre)
	p.Parent = root
	count += 1
	return p
end

local function lens(name, cf)
	local p = mesh(name, cf, Enum.Material.Neon, Color3.fromRGB(150, 150, 150))
	if p then
		p.CastShadow = false
	end
	return p
end

local function text(size, cf, words, color, face)
	local board = ghost(part("Text", size, cf))
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0 -- at 0.3 the signs went dark at night
	gui.Brightness = 1
	gui.MaxDistance = 2000
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -40, 1, -40)
	label.Position = UDim2.fromOffset(20, 20)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(240, 240, 236)
	label.Text = words
	label.Parent = gui
end

local function at(x, y, z)
	return CFrame.new(SITE + Vector3.new(x, y, z))
end
local TURN = CFrame.Angles(0, math.pi, 0)
local started = os.clock()
local lampLights = {}

--------------------------------------------------------------------------
-- the raised bay road: runs toward -Z, deck top at y = 40
--------------------------------------------------------------------------
local DECK, LENGTH, HALF = 40, 600, 30
do
	part("Deck", Vector3.new(HALF * 2, 2, LENGTH), at(0, DECK - 1, -LENGTH / 2), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
	part("Girder", Vector3.new(30, 5, LENGTH), at(0, DECK - 4.5, -LENGTH / 2), Color3.fromRGB(140, 138, 132), Enum.Material.Concrete)
	part("Ground", Vector3.new(400, 1, LENGTH + 200), at(0, -0.5, -LENGTH / 2), Color3.fromRGB(52, 56, 52), Enum.Material.Concrete)
	for k = 0, LENGTH / 25 - 1 do
		local z = -12.5 - k * 25
		mesh("DeckEdge", at(HALF, DECK, z))
		mesh("DeckEdge", at(-HALF, DECK, z) * TURN)
	end
	for _, side in { -1, 1 } do
		part("WallBox", Vector3.new(1.3, 4.5, LENGTH), at(side * (HALF + 0.65), DECK + 2.25, -LENGTH / 2)).Transparency = 1
	end
	-- lane lines: shoulder 3.5 on the left, four lanes of 12.5, shoulder 6.5 on the right
	for i, x in { -26.5, -14, -1.5, 11, 23.5 } do
		if i == 1 or i == 5 then
			ghost(part("Edge", Vector3.new(0.6, 0.06, LENGTH), at(x, DECK + 0.03, -LENGTH / 2), LINE), true)
		else
			for k = 0, math.floor(LENGTH / 73) do
				ghost(part("Dash", Vector3.new(0.6, 0.06, 30), at(x, DECK + 0.03, -15 - k * 73), LINE), true)
			end
		end
	end
	-- single piers every 100: head under the girder, a stretched column, a base on the ground
	for z = -50, -LENGTH + 50, -100 do
		mesh("PierSingle", at(0, DECK - 7, z))
		mesh("PierSingleShaft", at(0, DECK - 14, z), nil, nil, DECK - 14 - 3)
		mesh("PierSingleBase", at(0, 0, z))
	end
	-- lamps on the wall, alternate sides, each with one light where the head is
	local function lamp(x, z, turned)
		local cf = at(x, DECK + 3.5, z) * (if turned then TURN else CFrame.identity)
		mesh("WallLamp", cf, Enum.Material.Metal)
		lens("WallLampLens", cf)
		local aim = ghost(part("LampAim", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(-8.5, 30.2, 0)))
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Color = SODIUM
		l.Brightness = 2.1
		l.Range = 110
		l.Angle = 150
		l.Shadows = false
		l.Parent = aim
		table.insert(lampLights, l)
	end
	for k = 0, 5 do
		lamp(HALF + 0.85, -25 - k * 100, false)
		lamp(-HALF - 0.85, -75 - k * 100, true)
	end
	-- one sign bridge: its legs stand just outside the walls
	local sign = at(0, DECK, -300)
	mesh("SignBridge", sign, Enum.Material.Metal)
	local face = mesh("SignBridgeLens", sign, Enum.Material.SmoothPlastic)
	if face then
		face.CastShadow = false
	end
	text(Vector3.new(21.5, 8.6, 0.1), sign * CFrame.new(-13.5, 23.5, 2.2), "BAY ROUTE\nHARBOR   AIRPORT", nil, Enum.NormalId.Back)
	text(Vector3.new(21.5, 8.6, 0.1), sign * CFrame.new(13.5, 23.5, 2.2), "INNER LOOP\nEXIT 12   1 MILE", nil, Enum.NormalId.Back)
	-- a ramp nose near the start
	mesh("RampNose", at(0, DECK, -40))
	lens("RampNoseLens", at(0, DECK, -40))
	part("NoseBox", Vector3.new(6, 3.5, 12), at(0, DECK + 1.75, -46)).Transparency = 1
end

--------------------------------------------------------------------------
-- a tunnel stub on the ground: a 30-wide road, 36 between the walls
--------------------------------------------------------------------------
do
	local TX = -240
	part("TunnelRoad", Vector3.new(36, 1, 330), at(TX, -0.2, -165), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
	mesh("TunnelPortal", at(TX, 0.3, -150))
	for k = 0, 5 do
		local z = -150 - 5 - 12.5 - k * 25
		for _, side in { -1, 1 } do
			local cf = at(TX + side * 15.6, 0.3, z) * (if side == 1 then CFrame.identity else TURN)
			mesh("TunnelTile", cf, Enum.Material.SmoothPlastic)
			lens("TunnelTileLens", cf)
			local glow = ghost(part("TunnelGlow", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(-2.4, 15.5, 0)))
			local l = Instance.new("PointLight")
			l.Color = Color3.fromRGB(255, 232, 196)
			l.Brightness = 0.85 -- 1.2 washed the cream tiles out at night
			l.Range = 40
			l.Shadows = false
			l.Parent = glow
		end
		mesh("TunnelCeiling", at(TX, 0.3, z))
	end
	part("TunnelRoof", Vector3.new(40, 1.5, 155), at(TX, 20.3, -232.5), Color3.fromRGB(26, 25, 24), Enum.Material.Concrete)
	for _, side in { -1, 1 } do
		part("TunnelSide", Vector3.new(1, 19, 155), at(TX + side * 18.6, 9.8, -232.5), Color3.fromRGB(26, 25, 24), Enum.Material.Concrete)
	end
	for _, x in { -5.8, 5.8 } do
		ghost(part("Edge", Vector3.new(0.6, 0.06, 330), at(TX + x * 2, 0.33, -165), LINE), true)
	end
	for k = 0, 4 do
		ghost(part("Dash", Vector3.new(0.6, 0.06, 30), at(TX, 0.33, -15 - k * 73), LINE), true)
	end
end

--------------------------------------------------------------------------
-- one bridge tower with a piece of deck through it
--------------------------------------------------------------------------
do
	local BX = 700
	mesh("BridgeTower", at(BX, 180, -300), Enum.Material.SmoothPlastic)
	lens("BridgeTowerLens", at(BX, 180, -300))
	part("BridgeDeck", Vector3.new(90, 6, 900), at(BX, 177, -300), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
end

-- road lamps burn from dusk to dawn only (by day they lit the piers under the deck yellow)
task.spawn(function()
	local Lighting = game:GetService("Lighting")
	while root.Parent do
		local on = Lighting.ClockTime >= 18.4 or Lighting.ClockTime < 6.4
		for _, l in lampLights do
			l.Enabled = on
		end
		task.wait(2)
	end
end)

root.Parent = workspace
print(string.format("[DevHighway] test stretch: %d parts, built in %.1f s (Studio-only look target)", count, os.clock() - started))
