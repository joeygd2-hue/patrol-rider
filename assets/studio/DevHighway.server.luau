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
	local function lamp(x, z, turned, tall)
		local cf = at(x, DECK + 3.5, z) * (if turned then TURN else CFrame.identity)
		mesh(if tall then "WallLampTall" else "WallLamp", cf, Enum.Material.Metal)
		lens(if tall then "WallLampTallLens" else "WallLampLens", cf)
		local aim = ghost(part("LampAim", Vector3.new(0.4, 0.4, 0.4), cf * CFrame.new(-8.5, if tall then 41.7 else 30.2, 0)))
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
		lamp(HALF + 0.85, -25 - k * 100, false, false)
		lamp(-HALF - 0.85, -75 - k * 100, true, true) -- the tall lamp on the left, to compare
	end
	-- an 18-high noise wall on the right for the last 200 studs: it stands on the wall
	for k = 0, 7 do
		local cf = at(HALF + 0.85, DECK + 3.5, -400 - 12.5 - k * 25)
		mesh("NoiseWall18", cf, Enum.Material.Metal)
		local pane = mesh("NoiseWall18Glass", cf, Enum.Material.Glass, Color3.fromRGB(196, 216, 228))
		if pane then
			pane.Transparency = 0.6
			pane.CastShadow = false
		end
	end
	-- one sign bridge: its legs stand just outside the walls
	local sign = at(0, DECK, -300)
	mesh("SignBridge", sign, Enum.Material.Metal)
	local face = mesh("SignBridgeLens", sign, Enum.Material.SmoothPlastic)
	if face then
		face.CastShadow = false
	end
	-- the light bar over each panel shines back on its face
	for _, x in { -13.5, 13.5 } do
		local bar = ghost(part("SignLight", Vector3.new(21, 0.2, 0.2), sign * CFrame.new(x, 29.4, 4.2)))
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Front
		l.Color = Color3.fromRGB(255, 244, 224)
		l.Brightness = 1.4
		l.Range = 16
		l.Angle = 120
		l.Shadows = false
		l.Parent = bar
		bar.CFrame = sign * CFrame.new(x, 29.4, 4.2) * CFrame.Angles(math.rad(-55), 0, 0)
		table.insert(lampLights, l)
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
-- the bridge: two towers 2,000 apart, a main cable each side on a parabola, hangers every 54
--------------------------------------------------------------------------
do
	local BX, Z0, Z1, DECK_Y, TOP, LOW = 700, -300, -2300, 180, 457, 198
	local function strung(name, p0, p1)
		local src = kit:FindFirstChild(name)
		if not src then
			return
		end
		local p = src:Clone()
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.SmoothPlastic
		p.Size = Vector3.new(p.Size.X, p.Size.Y, (p1 - p0).Magnitude + 0.3)
		p.CFrame = CFrame.lookAt((p0 + p1) / 2, p1)
		p.Parent = root
		count += 1
	end
	for _, z in { Z0, Z1 } do
		mesh("BridgeTower", at(BX, DECK_Y, z), Enum.Material.SmoothPlastic)
		lens("BridgeTowerLens", at(BX, DECK_Y, z))
	end
	part("BridgeDeck", Vector3.new(90, 6, 2040), at(BX, DECK_Y - 3, (Z0 + Z1) / 2), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
	for _, zc in { Z0 + 420, Z1 - 420 } do
		part("BridgeDeck", Vector3.new(90, 6, 800), at(BX, DECK_Y - 3, zc), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
	end
	for _, side in { -1, 1 } do
		part("BridgeWall", Vector3.new(1.3, 3.5, 3640), at(BX + side * 44.35, DECK_Y + 1.75, (Z0 + Z1) / 2), Color3.fromRGB(150, 156, 166), Enum.Material.Concrete)
	end
	local mid, halfSpan = (Z0 + Z1) / 2, math.abs(Z1 - Z0) / 2
	local function cableY(z)
		local t = (z - mid) / halfSpan
		return LOW + (TOP - LOW) * t * t
	end
	local hanger = kit:FindFirstChild("BridgeHanger")
	for _, side in { -1, 1 } do
		local x = BX + side * 52
		local n = 80
		for k = 0, n - 1 do
			local za, zb = Z0 + (Z1 - Z0) * k / n, Z0 + (Z1 - Z0) * (k + 1) / n
			strung("BridgeCable", SITE + Vector3.new(x, cableY(za), za), SITE + Vector3.new(x, cableY(zb), zb))
		end
		for _, span in { { Z0, Z0 + 700 }, { Z1, Z1 - 700 } } do -- the back spans down to the anchorages
			local m = 26
			for k = 0, m - 1 do
				local ta, tb = k / m, (k + 1) / m
				local function point(t)
					return SITE + Vector3.new(x, TOP + (DECK_Y + 4 - TOP) * t, span[1] + (span[2] - span[1]) * t)
				end
				strung("BridgeCable", point(ta), point(tb))
			end
			part("Anchorage", Vector3.new(26, 30, 60), at(x, DECK_Y - 9, span[2]), Color3.fromRGB(150, 156, 166), Enum.Material.Concrete)
		end
		if hanger then
			for z = Z0 - 54, Z1 + 54, -54 do
				local top = cableY(z) - 1
				local len = top - (DECK_Y + 3.5)
				local p = hanger:Clone()
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Material = Enum.Material.SmoothPlastic
				p.Size = Vector3.new(p.Size.X, len, p.Size.Z)
				p.CFrame = at(x - side * 7.6, top - len / 2, z)
				p.Parent = root
				count += 1
			end
		end
	end
end

--------------------------------------------------------------------------
-- background buildings: near ones just behind the walls, middle and far ones for the horizon
--------------------------------------------------------------------------
local windowParts = { A = {}, B = {}, C = {}, Far = {} }
do
	local skyline = props:WaitForChild("skyline", 30)
	local function piece(name, cf)
		local src = skyline and skyline:FindFirstChild(name)
		if not src then
			return nil
		end
		local p = src:Clone()
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.SmoothPlastic
		p.CFrame = cf * CFrame.new(src:GetAttribute("Centre") or Vector3.zero)
		p.Parent = root
		count += 1
		return p
	end
	local function building(name, level, x, z, turn)
		local cf = at(x, 0, z) * CFrame.Angles(0, turn or 0, 0)
		local full = name .. (if level == "near" then "" else if level == "mid" then "Mid" else "Far")
		piece(full, cf)
		if level == "far" then
			local w = piece(name .. "FarLens", cf)
			if w then
				w.CastShadow = false
				table.insert(windowParts.Far, w)
			end
		else
			for _, letter in { "A", "B", "C" } do
				local w = piece(full .. "Lens" .. letter, cf)
				if w then
					w.CastShadow = false
					table.insert(windowParts[letter], w)
				end
			end
		end
	end
	local Q = math.pi / 2
	-- right of the road, close behind the wall
	building("TowerB", "near", 125, -80)
	building("SlabA", "near", 110, -240, Q)
	building("TowerC", "near", 135, -410)
	building("TowerA", "near", 130, -545)
	-- left of the road beyond the tunnel stub: near, then middle, then far
	building("TowerA", "near", -130, -430)
	building("SlabA", "near", -115, -575, Q)
	building("TowerC", "mid", -300, -480)
	building("TowerB", "mid", -330, -640, Q)
	building("TowerA", "mid", -430, -390)
	building("TowerA", "far", -660, -500)
	building("TowerC", "far", -720, -660)
	building("TowerB", "far", -620, -360)
	building("SlabA", "far", -560, -610, Q)
	-- ahead of the driver, past the end of the test road
	building("TowerA", "mid", 70, -900)
	building("TowerB", "mid", -95, -1010, Q)
	building("TowerC", "mid", 190, -1040)
	building("TowerC", "far", 150, -1260)
	building("TowerA", "far", -210, -1330)
	building("TowerB", "far", -20, -1420)
end

-- by the clock: road lamps and sign lights burn from dusk to dawn (by day they lit the piers under the
-- deck yellow); windows are dark glass by day and about a third of them burn at night
task.spawn(function()
	local Lighting = game:GetService("Lighting")
	local shown: boolean? = nil
	local DAY_GLASS = Color3.fromRGB(52, 66, 84)
	local looks = { -- night look of each window group: material and colour (Neon at half value does not bloom)
		-- seen in Studio: (128, 107, 75) warm with a blue Neon second group was loud, a wall of orange and
		-- blue slabs. One warm group at a lower value, the other two dark, reads as a city at night.
		A = { Enum.Material.Neon, Color3.fromRGB(100, 90, 70) },
		B = { Enum.Material.SmoothPlastic, Color3.fromRGB(16, 19, 24) },
		C = { Enum.Material.SmoothPlastic, Color3.fromRGB(30, 36, 46) },
		Far = { Enum.Material.Neon, Color3.fromRGB(84, 74, 56) },
	}
	while root.Parent do
		-- the game keeps the shown clock on each client now, so the server's ClockTime is not what the
		-- player sees; a pinned DebugClock (how I test) wins
		local pin = workspace:GetAttribute("DebugClock")
		local clock = if type(pin) == "number" then pin else Lighting.ClockTime
		local on = clock >= 18.4 or clock < 6.4
		if on ~= shown then
			shown = on
			for _, l in lampLights do
				l.Enabled = on
			end
			for group, parts in windowParts do
				for _, w in parts do
					w.Material = if on then looks[group][1] else Enum.Material.SmoothPlastic
					w.Color = if on then looks[group][2] else DAY_GLASS
					w.Reflectance = if on then 0 else 0.25
				end
			end
		end
		task.wait(2)
	end
end)

root.Parent = workspace
print(string.format("[DevHighway] test stretch: %d parts, built in %.1f s (Studio-only look target)", count, os.clock() - started))
