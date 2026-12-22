--!nonstrict
--[[
	DevExpressway (Studio only, never shipped): a hand-laid look target for the map. It builds one
	closed loop of elevated night expressway at real scale, far outside the generated city, and moves
	the player's car onto it after deploy. Original layout; the numbers come from measuring the
	owner's reference recording (lane count, wall types, lamp spacing, tower density).

	Scale: 1 stud = 0.28 m. Lane 12 studs (3.4 m), three lanes each way, concrete median with a green
	anti-glare strip, sodium lamps on the median every 100 studs, towers with lit window grids.

	Switch off: set the Workspace attribute DevExpressway to false before pressing Play.
]]
local RunService = game:GetService("RunService")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")

if not RunService:IsStudio() or workspace:GetAttribute("DevExpressway") == false then
	return
end

local IMG = {
	asphalt = { "rbxassetid://104917468421534", "rbxassetid://113778254834302", "rbxassetid://90015507117600" },
	concrete = { "rbxassetid://88392930931403", "rbxassetid://84723236962982", "rbxassetid://92094216765515" },
	night = { "rbxassetid://106359247871948", "rbxassetid://116863422742165", "rbxassetid://75437193712774", "rbxassetid://123077947665053" },
	nightTile = { Vector2.new(64, 144), Vector2.new(48, 96), Vector2.new(64, 144), Vector2.new(48, 96) },
}

local ORIGIN = Vector3.new(0, 60, 14000) -- deck surface height 60 above the slice's ground
local LANE, LANES = 12, 3
local MEDIAN = 3
local SHOULDER_IN, SHOULDER_OUT = 2.5, 4.5
local HALF = MEDIAN / 2 + SHOULDER_IN + LANE * LANES + SHOULDER_OUT -- to the inside face of the outer wall
local WALL = 2.4
local DECK = (HALF + WALL) * 2
local STRAIGHT, RADIUS = 2000, 700
-- Measured against the owner's recording: the lit road there is olive yellow under a black sky, so the
-- yellow has to come from the lamps (saturated, long reach) and not from the ambient light.
local SODIUM = Color3.fromRGB(255, 222, 96)
local CONCRETE = Color3.fromRGB(140, 137, 130)
local WHITE, YELLOW = Color3.fromRGB(176, 176, 170), Color3.fromRGB(176, 134, 24)

-- No MaterialVariants here: a place that carries them makes Studio upload a texture pack on every
-- open. The asphalt grain is a plain Texture on the deck instead.

local root = Instance.new("Model")
root.Name = "DevExpressway"
local count = 0

local function part(parent, name, size, cf, color, material, variantName)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	count += 1
	return p
end

local function mark(parent, size, cf, color)
	local p = part(parent, "Line", size, cf, color, Enum.Material.SmoothPlastic)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- centre line: a stadium loop, as frames (X right, -Z forward) with a length each
local frames = {}
do
	local pos, heading = ORIGIN + Vector3.new(RADIUS, 0, STRAIGHT / 2), 0
	local function push(len, turn)
		local cf = CFrame.new(pos) * CFrame.Angles(0, heading + turn / 2, 0)
		table.insert(frames, { cf = cf * CFrame.new(0, 0, -len / 2), len = len, turn = turn })
		pos = (cf * CFrame.new(0, 0, -len)).Position
		heading += turn
	end
	local arcSegs = 88
	local arcLen = math.pi * RADIUS / arcSegs
	for _ = 1, 2 do
		for _ = 1, STRAIGHT / 50 do
			push(50, 0)
		end
		for _ = 1, arcSegs do
			push(arcLen, math.pi / arcSegs)
		end
	end
end

local rng = Random.new(20261222)
local TUNNEL = { 150, 166 } -- segment range on the second straight
local NOISE = { { 6, 22 }, { 100, 118 }, { 200, 214 } }
local RAIL = { { 60, 84 } } -- outer edge carries the steel W-beam instead of the concrete barrier
local function inRange(i, ranges)
	for _, r in ranges do
		if i >= r[1] and i <= r[2] then
			return true
		end
	end
	return false
end

-- road kit meshes modelled in Blender (assets/blender/roadkit), delivered for this playtest by DevMeshTemplates
local kit = nil
do
	local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 10)
	local props = assets and assets:WaitForChild("props", 10)
	kit = props and props:WaitForChild("roadkit", 20)
	if not kit then
		warn("[DevExpressway] road kit meshes not found, using plain boxes")
	end
end

local function mesh(parent, name, cf, length, material, color)
	local src = kit and kit:FindFirstChild(name)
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

local function hide(p)
	p.Transparency = 1
	p.CastShadow = false
end

local function segment(i, f)
	local folder = Instance.new("Model")
	folder.Name = "Seg" .. i
	local cf, len = f.cf, f.len
	local long = len + 2 * (DECK / 2) * math.tan(math.abs(f.turn) / 2) + 0.2
	local tunnel = i >= TUNNEL[1] and i <= TUNNEL[2]
	local noise = not tunnel and inRange(i, NOISE)
	local pieces = math.max(1, math.round(len / 25))
	local plen = long / pieces
	local wallX = HALF + WALL / 2
	-- deck
	local deck = part(folder, "Deck", Vector3.new(DECK, 2.4, long), cf * CFrame.new(0, -1.2, 0), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
	local grain = Instance.new("Texture")
	grain.Face = Enum.NormalId.Top
	grain.Texture = IMG.asphalt[1]
	grain.StudsPerTileU = 24
	grain.StudsPerTileV = 24
	grain.Parent = deck
	local under = part(folder, "Girder", Vector3.new(DECK - 14, 5, long), cf * CFrame.new(0, -4.9, 0), Color3.fromRGB(150, 147, 140), Enum.Material.Concrete)
	under.CanCollide = false
	-- walls: a box for the collision, the modelled barrier for the look
	for _, x in { -wallX, 0, wallX } do
		local box = part(folder, if x == 0 then "Median" else "Wall", Vector3.new(if x == 0 then MEDIAN else WALL, 3.7, long), cf * CFrame.new(x, 1.85, 0), CONCRETE, Enum.Material.Concrete)
		if kit then
			hide(box)
		end
		for k = 1, pieces do
			local z = -long / 2 + (k - 0.5) * plen
			local at = cf * CFrame.new(x, 0, z)
			local side = if x > 0 then 1 else -1
			local faceRoad = if x > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			if tunnel and x ~= 0 then
				-- kerb, ribbed cladding and cable tray; the kerb face stands where the barrier face was
				mesh(folder, "TunnelWall", cf * CFrame.new(side * HALF, 0, z) * faceRoad, plen + 0.05, Enum.Material.SmoothPlastic)
			elseif x ~= 0 and inRange(i, RAIL) then
				mesh(folder, "GuardRail", cf * CFrame.new(side * (HALF + 0.7), 0, z) * faceRoad, plen + 0.05, Enum.Material.Metal, Color3.fromRGB(170, 172, 176))
			else
				mesh(folder, "Barrier", at, plen + 0.05, Enum.Material.Concrete, Color3.fromRGB(132, 129, 122))
			end
			if x == 0 then
				if not tunnel then
					mesh(folder, "GlareScreen", at * CFrame.new(0, 3.6, 0), plen, Enum.Material.SmoothPlastic, Color3.fromRGB(190, 190, 190))
				end
			elseif noise then
				local turn = if x > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
				mesh(folder, "NoiseWall", at * CFrame.new(0, 3.6, 0) * turn, plen, Enum.Material.Metal)
				local glass = mesh(folder, "NoiseGlass", at * CFrame.new(0, 3.6, 0) * turn, plen, Enum.Material.Glass)
				if glass then
					glass.Transparency = 0.45
				end
			elseif not tunnel and not inRange(i, RAIL) then
				mesh(folder, "ParapetRail", at * CFrame.new(0, 3.6, 0), plen, Enum.Material.Metal, Color3.fromRGB(150, 150, 150))
			end
		end
		if tunnel and x ~= 0 then
			-- the rock behind the cladding, so nothing shows through the joints
			local side = if x > 0 then 1 else -1
			part(folder, "TunnelBack", Vector3.new(1.5, 19, long), cf * CFrame.new(side * (HALF + WALL + 0.8), 9.5, 0), Color3.fromRGB(26, 44, 42), Enum.Material.SmoothPlastic)
		end
	end
	-- lane markings
	for _, side in { -1, 1 } do
		local x0 = MEDIAN / 2 + SHOULDER_IN
		mark(folder, Vector3.new(0.6, 0.06, long), cf * CFrame.new(side * (x0 - 0.9), 0.03, 0), YELLOW)
		mark(folder, Vector3.new(0.6, 0.06, long), cf * CFrame.new(side * (x0 + LANE * LANES + 0.9), 0.03, 0), WHITE)
		for lane = 1, LANES - 1 do
			for k = 1, pieces do
				mark(folder, Vector3.new(0.5, 0.06, 10), cf * CFrame.new(side * (x0 + LANE * lane), 0.03, -len / 2 + (k - 0.5) * len / pieces), WHITE)
			end
		end
	end
	-- small things that make a deck read as built: a steel joint over every pier, drain grates at the
	-- kerb, an emergency phone now and then
	if i % 4 == 0 and not tunnel then
		local across = math.ceil((HALF * 2) / 25)
		for k = 1, across do
			local x = -HALF + (k - 0.5) * (HALF * 2 / across)
			mesh(folder, "ExpansionJoint", cf * CFrame.new(x, 0.02, len / 2 - 1) * CFrame.Angles(0, math.pi / 2, 0), HALF * 2 / across + 0.02, Enum.Material.Metal)
		end
	end
	if i % 2 == 0 then
		for _, side in { -1, 1 } do
			mesh(folder, "DrainCover", cf * CFrame.new(side * (HALF - 1.1), 0.02, 0) * CFrame.Angles(0, math.pi / 2, 0), nil, Enum.Material.Metal)
		end
	end
	if i % 20 == 5 and not tunnel then
		for _, side in { -1, 1 } do
			local at = cf * CFrame.new(side * (HALF - 0.5), 0, 0) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
			mesh(folder, "PhoneBox", at, nil, Enum.Material.Metal)
			local face = mesh(folder, "PhoneBoxLens", at, nil, Enum.Material.SmoothPlastic)
			if face then
				face.CastShadow = false
				local gui = Instance.new("SurfaceGui")
				gui.Face = Enum.NormalId.Left
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 40
				gui.LightInfluence = 0.3
				gui.Brightness = 1
				gui.Parent = face
				local label = Instance.new("TextLabel")
				label.Size = UDim2.new(1, 0, 0, 96)
				label.BackgroundColor3 = Color3.fromRGB(228, 108, 22)
				label.BorderSizePixel = 0
				label.Font = Enum.Font.GothamBlack
				label.TextScaled = true
				label.TextColor3 = Color3.fromRGB(255, 255, 255)
				label.Text = "SOS"
				label.Parent = gui
			end
		end
	end
	-- piers under every fourth segment
	if i % 4 == 0 then
		if not mesh(folder, "Pier", cf * CFrame.new(0, -7.4, 0), nil, Enum.Material.Concrete) then
			part(folder, "PierCap", Vector3.new(DECK - 20, 7, 12), cf * CFrame.new(0, -10.9, 0), Color3.fromRGB(160, 156, 148), Enum.Material.Concrete)
			part(folder, "Pier", Vector3.new(16, 46, 10), cf * CFrame.new(0, -37.4, 0), Color3.fromRGB(160, 156, 148), Enum.Material.Concrete)
		end
	end
	-- lighting
	if tunnel then
		part(folder, "Ceiling", Vector3.new(DECK + 6, 2, long), cf * CFrame.new(0, 18.6, 0), Color3.fromRGB(26, 25, 24), Enum.Material.Concrete)
		-- one line of cream lamps along the top of each wall (WorldConfig.Tunnel: 8 long, every 12)
		local lamps = math.max(1, math.round(len / 12.5))
		for _, side in { -1, 1 } do
			local faceRoad = if side > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			for k = 1, lamps do
				-- on the cladding just under the cable tray (on the wall face the tray hides them)
				local at = cf * CFrame.new(side * (HALF + 2.1), 15.7, -len / 2 + (k - 0.5) * len / lamps) * faceRoad
				mesh(folder, "TunnelLamp", at, nil, Enum.Material.Metal)
				local lens = mesh(folder, "TunnelLampLens", at, nil, Enum.Material.Neon, Color3.fromRGB(255, 232, 196))
				if lens then
					lens.CastShadow = false
					-- the light hangs 5 studs out and 3.5 down from the lens, so it washes the wall and
					-- the road instead of a spot on the ceiling
					local hang = Instance.new("Attachment")
					hang.CFrame = CFrame.new(-5, -3.5, 0)
					hang.Parent = lens
					local l = Instance.new("PointLight")
					l.Color = Color3.fromRGB(255, 214, 160)
					l.Brightness = 0.95
					l.Range = 40
					l.Shadows = false
					l.Parent = hang
				end
			end
		end
		if i % 4 == 0 then
			local at = cf * CFrame.new(HALF + 2.12, 9, 0)
			mesh(folder, "TunnelSign", at, nil, Enum.Material.Metal)
			local lens = mesh(folder, "TunnelSignLens", at, nil, Enum.Material.Neon)
			if lens then
				lens.CastShadow = false
			end
		end
	elseif i % (if len > 40 then 2 else 4) == 0 then
		local base = cf * CFrame.new(0, 3.6, 0)
		local modelled = mesh(folder, "LightPole", base, nil, Enum.Material.Metal)
		local lens = mesh(folder, "LightPoleLens", base, nil, Enum.Material.Neon, Color3.fromRGB(255, 190, 110))
		if lens then
			lens.CastShadow = false
		end
		if not modelled then
			local pole = part(folder, "Pole", Vector3.new(0.9, 26, 0.9), cf * CFrame.new(0, 16.6, 0), Color3.fromRGB(70, 72, 76), Enum.Material.Metal)
			pole.CanCollide = false
		end
		for _, side in { -1, 1 } do
			local head = part(folder, "Lamp", Vector3.new(2.6, 0.2, 0.8), base * CFrame.new(side * 10.95, 29.45, 0), Color3.fromRGB(255, 196, 120), Enum.Material.Neon)
			head.CanCollide = false
			head.CastShadow = false
			if modelled then
				head.Transparency = 1
			end
			local l = Instance.new("SpotLight")
			l.Face = Enum.NormalId.Bottom
			l.Color = SODIUM
			l.Brightness = 2.1
			l.Range = 118
			l.Angle = 158
			l.Shadows = false
			l.Parent = head
		end
	end
	return folder
end

local SIGNS = {
	{ "MERIDIAN LOOP", "HARBOR  1 MILE" },
	{ "DOWNTOWN", "EXIT 4  ·  RIGHT LANE" },
	{ "AIRPORT  ·  BAYSIDE", "KEEP LEFT" },
	{ "NORTH SHORE", "TUNNEL AHEAD" },
}
local function gantry(i, f)
	local folder = Instance.new("Model")
	folder.Name = "Gantry" .. i
	local cf = f.cf
	local steel = Color3.fromRGB(82, 86, 90)
	if mesh(folder, "Gantry", cf, nil, Enum.Material.Metal) then
		for _, side in { -1, 1 } do
			local foot = part(folder, "Foot", Vector3.new(7, 2.4, 7), cf * CFrame.new(side * 50, -1.2, 0), CONCRETE, Enum.Material.Concrete)
			foot.CanCollide = false
		end
	else
		for _, side in { -1, 1 } do
			local col = part(folder, "Column", Vector3.new(1.6, 27, 1.6), cf * CFrame.new(side * (HALF + WALL + 1.2), 13.5, 0), steel, Enum.Material.Metal)
			col.CanCollide = false
		end
		local beam = part(folder, "Beam", Vector3.new(DECK + 4, 2.2, 2), cf * CFrame.new(0, 26, 0), steel, Enum.Material.Metal)
		beam.CanCollide = false
	end
	if (i // 20) % 2 == 1 and kit and kit:FindFirstChild("LaneSignal") then
		-- every second gantry carries variable speed heads, one over each lane, instead of boards
		for _, side in { -1, 1 } do
			for lane = 1, LANES do
				local x = side * (MEDIAN / 2 + SHOULDER_IN + LANE * (lane - 0.5))
				local at = cf * CFrame.new(x, 24.8, side * -1.2) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
				mesh(folder, "LaneSignal", at, nil, Enum.Material.Metal)
				local lens = mesh(folder, "LaneSignalLens", at, nil, Enum.Material.SmoothPlastic, Color3.fromRGB(10, 10, 12))
				if lens then
					lens.CastShadow = false
					local gui = Instance.new("SurfaceGui")
					gui.Face = Enum.NormalId.Back
					gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
					gui.PixelsPerStud = 30
					gui.LightInfluence = 0
					gui.Brightness = 1.2
					gui.MaxDistance = 1800
					gui.Parent = lens
					local ring = Instance.new("Frame")
					ring.AnchorPoint = Vector2.new(0.5, 0.5)
					ring.Position = UDim2.fromScale(0.5, 0.5)
					ring.Size = UDim2.fromScale(0.82, 0.82)
					ring.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
					ring.Parent = gui
					local round = Instance.new("UICorner")
					round.CornerRadius = UDim.new(0.5, 0)
					round.Parent = ring
					local stroke = Instance.new("UIStroke")
					stroke.Color = Color3.fromRGB(235, 40, 34)
					stroke.Thickness = 12
					stroke.Parent = ring
					local number = Instance.new("TextLabel")
					number.Size = UDim2.fromScale(0.8, 0.6)
					number.Position = UDim2.fromScale(0.1, 0.2)
					number.BackgroundTransparency = 1
					number.Font = Enum.Font.GothamBold
					number.TextScaled = true
					number.TextColor3 = Color3.fromRGB(255, 250, 235)
					number.Text = if lane == 1 then "75" elseif lane == 2 then "65" else "55"
					number.Parent = ring
				end
			end
		end
		return folder
	end
	local text = SIGNS[(i // 20) % #SIGNS + 1]
	for _, side in { -1, 1 } do
		-- each carriageway reads its own board, facing oncoming drivers on that side
		local boardX = side * (MEDIAN / 2 + SHOULDER_IN + LANE * LANES / 2)
		local turn = CFrame.Angles(0, if side == 1 then 0 else math.pi, 0)
		local board = nil
		local hung = cf * CFrame.new(boardX, 24.8, 0) * turn -- the kit board hangs from the truss's lower chord
		if mesh(folder, "SignBoard", hung, nil, Enum.Material.Metal) then
			board = mesh(folder, "SignBoardLens", hung, nil, Enum.Material.SmoothPlastic, Color3.fromRGB(8, 92, 58))
		end
		if not board then
			board = part(folder, "Board", Vector3.new(34, 11, 0.6), cf * CFrame.new(boardX, 26.1, side * -1.5) * turn, Color3.fromRGB(8, 92, 58), Enum.Material.SmoothPlastic)
		end
		board.CanCollide = false
		board.CastShadow = false
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0.25
		gui.Brightness = 1.4
		gui.MaxDistance = 2500
		gui.Parent = board
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(1, -24, 1, -24)
		frame.Position = UDim2.fromOffset(12, 12)
		frame.BackgroundTransparency = 1
		frame.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = WHITE
		stroke.Thickness = 5
		stroke.Parent = frame
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 22)
		corner.Parent = frame
		for row, line in text do
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(0.92, if row == 1 then 0.5 else 0.32)
			label.Position = UDim2.fromScale(0.04, if row == 1 then 0.06 else 0.6)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.GothamBold
			label.TextScaled = true
			label.TextColor3 = WHITE
			label.Text = line
			label.Parent = frame
		end
	end
	return folder
end

local function tower(at, yaw, w, d, h, style)
	local body = part(root, "Tower", Vector3.new(w, h, d), CFrame.new(at.X, h / 2, at.Z) * CFrame.Angles(0, yaw, 0), Color3.fromRGB(16, 18, 24), Enum.Material.SmoothPlastic)
	body.CastShadow = false
	local tile = IMG.nightTile[style]
	local scale = if h > 360 then 0.42 else 0.34
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 4
		gui.LightInfluence = 0
		gui.Brightness = 1.5
		gui.MaxDistance = 6000
		gui.Parent = body
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = IMG.night[style]
		img.ScaleType = Enum.ScaleType.Tile
		img.TileSize = UDim2.fromOffset(tile.X * 4 * scale, tile.Y * 4 * scale)
		img.Parent = gui
	end
	if h > 150 and kit and kit:FindFirstChild("TowerCrown") then
		-- hand-modelled top instead of a flat roof: parapet, plant room, mast, red beacons
		local k = math.min(w, d) / 40
		local top = CFrame.new(at.X, h, at.Z) * CFrame.Angles(0, yaw, 0)
		for _, name in { "TowerCrown", "TowerCrownLens" } do
			local p = mesh(root, name, top, nil, if name == "TowerCrown" then Enum.Material.Concrete else Enum.Material.Neon)
			if p then
				local c = kit[name]:GetAttribute("Centre") or Vector3.zero
				p.Size = Vector3.new(p.Size.X * k, p.Size.Y, p.Size.Z * k)
				p.CFrame = top * CFrame.new(c.X * k, c.Y, c.Z * k)
				p.CastShadow = false
			end
		end
	elseif h > 300 and rng:NextNumber() < 0.5 then
		local beacon = part(root, "Beacon", Vector3.new(2, 2, 2), CFrame.new(at.X, h + 9, at.Z), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		beacon.CanCollide = false
		local mast = part(root, "Mast", Vector3.new(0.8, 16, 0.8), CFrame.new(at.X, h + 8, at.Z), Color3.fromRGB(60, 60, 64), Enum.Material.Metal)
		mast.CanCollide = false
	end
end

-- Buildings from the kit's facade modules (25 wide, one 12-stud floor high, street on the module's -X).
local GROUND = ORIGIN.Y - 60
-- Lit window glass. Neon at half value: at full value every window blooms into a white slab.
local PANES = { Color3.fromRGB(128, 107, 75), Color3.fromRGB(128, 116, 98), Color3.fromRGB(103, 112, 128), Color3.fromRGB(128, 98, 60) }
local ADS = { "MERIDIAN FM 98.6", "HARBOR CITY BANK", "NORTH SHORE OUTLETS", "BELTWAY TIRE & LUBE" }
local function facade(f, side, offset, bays, floors, kind)
	local model = Instance.new("Model")
	model.Name = kind
	local wide = bays * 25
	local turn = if side > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)
	local front = f.cf * CFrame.new(side * offset, GROUND - f.cf.Position.Y, 0) * turn -- wall plane, at ground level
	local depth = if kind == "CarPark" then 60 else 44
	local set = if kind == "CarPark" then 6.5 else 0
	local body = part(model, "Body", Vector3.new(depth - set, floors * 12, wide), front * CFrame.new(set + (depth - set) / 2, floors * 6, 0), if kind == "CarPark" then Color3.fromRGB(40, 41, 44) else Color3.fromRGB(96, 92, 84), Enum.Material.Concrete)
	body.CastShadow = false
	for level = 3, floors - 1 do -- the floors below the deck are never seen from the road
		for bay = 1, bays do
			local at = front * CFrame.new(0, level * 12, -wide / 2 + (bay - 0.5) * 25)
			if kind == "CarPark" then
				mesh(model, "CarParkLevel", at, nil, Enum.Material.Concrete)
				local lens = mesh(model, "CarParkLens", at, nil, Enum.Material.Neon, Color3.fromRGB(232, 240, 255))
				if lens then
					lens.CastShadow = false
					local l = Instance.new("PointLight")
					l.Color = Color3.fromRGB(226, 236, 255)
					l.Brightness = 1.3
					l.Range = 30
					l.Shadows = false
					l.Parent = lens
				end
			else
				mesh(model, "BalconyBay", at, nil, Enum.Material.Concrete)
				local lit = rng:NextNumber() < 0.62
				local lens = mesh(model, "BalconyBayLens", at, nil, if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic, if lit then PANES[rng:NextInteger(1, #PANES)] else Color3.fromRGB(18, 20, 26))
				if lens then
					lens.CastShadow = false
					if lit and rng:NextNumber() < 0.3 then
						-- a lit room spills onto its balcony: this is what makes the railing and fins show
						local spill = Instance.new("Attachment")
						spill.CFrame = CFrame.new(-2.2, 1.5, 0)
						spill.Parent = lens
						local l = Instance.new("PointLight")
						l.Color = Color3.new(lens.Color.R * 2, lens.Color.G * 2, lens.Color.B * 2)
						l.Brightness = 0.8
						l.Range = 20
						l.Shadows = false
						l.Parent = spill
					end
				end
			end
		end
	end
	if kind == "CarPark" then
		part(model, "Roof", Vector3.new(depth, 1, wide), front * CFrame.new(depth / 2 - 0.25, floors * 12 - 0.5, 0), Color3.fromRGB(120, 118, 112), Enum.Material.Concrete)
	else
		mesh(model, "RoofPlant", front * CFrame.new(22, floors * 12, 0), nil, Enum.Material.Metal)
		if bays >= 4 then
			local at = front * CFrame.new(5, floors * 12, wide / 2 - 24)
			mesh(model, "Billboard", at, nil, Enum.Material.Metal)
			local board = mesh(model, "BillboardLens", at, nil, Enum.Material.SmoothPlastic, Color3.fromRGB(236, 238, 240))
			if board then
				board.CastShadow = false
				local gui = Instance.new("SurfaceGui")
				gui.Face = Enum.NormalId.Left
				gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				gui.PixelsPerStud = 12
				gui.LightInfluence = 0
				gui.Brightness = 1.1
				gui.MaxDistance = 3000
				gui.Parent = board
				local hue = rng:NextNumber()
				local back = Instance.new("Frame")
				back.Size = UDim2.fromScale(1, 1)
				back.BorderSizePixel = 0
				back.BackgroundColor3 = Color3.fromHSV(hue, 0.75, 0.5)
				back.Parent = gui
				local label = Instance.new("TextLabel")
				label.Size = UDim2.new(1, -40, 1, -40)
				label.Position = UDim2.fromOffset(20, 20)
				label.BackgroundTransparency = 1
				label.Font = Enum.Font.GothamBlack
				label.TextScaled = true
				label.TextColor3 = Color3.fromRGB(250, 250, 245)
				label.Text = ADS[rng:NextInteger(1, #ADS)]
				label.Parent = back
			end
		end
	end
	model.Parent = root
end

-- build, a few segments per frame so the server keeps breathing
local started = os.clock()
part(root, "Ground", Vector3.new(6200, 2, 7400), CFrame.new(ORIGIN.X, -1, ORIGIN.Z), Color3.fromRGB(12, 14, 17), Enum.Material.Asphalt)
for i, f in frames do
	segment(i, f).Parent = root
	if i % 20 == 10 and not (i >= TUNNEL[1] - 2 and i <= TUNNEL[2] + 2) then
		gantry(i, f).Parent = root
	end
	-- towers on both sides, set back from the deck
	if i % 3 == 0 then
		for _, side in { -1, 1 } do
			if rng:NextNumber() < 0.72 then
				local w, d = rng:NextInteger(70, 150), rng:NextInteger(70, 150)
				local h = if rng:NextNumber() < 0.18 then rng:NextInteger(380, 620) else rng:NextInteger(90, 300)
				local off = DECK / 2 + 90 + math.max(w, d) / 2 + rng:NextInteger(0, 420)
				local at = (f.cf * CFrame.new(side * off, 0, rng:NextInteger(-30, 30))).Position
				local inner = (at - ORIGIN) * Vector3.new(1, 0, 1)
				-- keep the infield open enough to read as a city, not a wall
				if side == 1 or inner.Magnitude > 120 then
					local _, yaw = f.cf:ToOrientation()
					tower(at, yaw + (if rng:NextNumber() < 0.25 then math.rad(rng:NextInteger(-20, 20)) else 0), w, d, h, rng:NextInteger(1, #IMG.night))
				end
			end
		end
	end
	if kit and kit:FindFirstChild("BalconyBay") and i % 8 == 3 and not (i >= TUNNEL[1] - 2 and i <= TUNNEL[2] + 2) then
		-- hand-modelled fronts close to the deck: flats on one side, a car park on the other
		local side = if (i // 8) % 2 == 0 then 1 else -1
		facade(f, side, DECK / 2 + 26, rng:NextInteger(4, 5), rng:NextInteger(8, 11), "Flats")
		if f.turn == 0 then
			facade(f, -side, DECK / 2 + 30, 4, rng:NextInteger(7, 8), "CarPark")
		end
	elseif i % 2 == 1 then
		for _, side in { -1, 1 } do
			if rng:NextNumber() < 0.6 then
				local w, d, h = rng:NextInteger(40, 90), rng:NextInteger(40, 80), rng:NextInteger(70, 128)
				local at = (f.cf * CFrame.new(side * (DECK / 2 + 22 + w / 2 + rng:NextInteger(0, 60)), 0, rng:NextInteger(-10, 10))).Position
				if side == 1 or ((at - ORIGIN) * Vector3.new(1, 0, 1)).Magnitude > 120 then
					local _, yaw = f.cf:ToOrientation()
					tower(at, yaw, w, d, h, rng:NextInteger(1, #IMG.night))
				end
			end
		end
	end
	if i % 12 == 0 then
		task.wait()
	end
end

-- Raised roads over and beside the loop, from the kit's box-girder span, flared pier head, column
-- and footing (CorridorConfig.Deck sizes: 34 wide, 19 girder, 8 x 9 column).
local function viaduct(name, startCf, spans, skipPier)
	local model = Instance.new("Model")
	model.Name = name
	local ground = ORIGIN.Y - 60
	for k = 1, spans do
		local cf = startCf * CFrame.new(0, 0, -(k - 0.5) * 50)
		mesh(model, "DeckSpan", cf, nil, Enum.Material.Concrete)
		local road = part(model, "Road", Vector3.new(31.6, 0.3, 50), cf * CFrame.new(0, -0.05, 0), Color3.fromRGB(58, 58, 62), Enum.Material.Asphalt)
		road.CastShadow = false
		-- without a light under it the girder is a black shape against a black sky
		local glow = part(model, "UnderLight", Vector3.new(1, 1, 1), cf * CFrame.new(0, -14, 0), Color3.new(), Enum.Material.SmoothPlastic)
		glow.Transparency = 1
		glow.CanCollide = false
		glow.CanQuery = false
		local under = Instance.new("PointLight")
		under.Color = SODIUM
		under.Brightness = 0.9
		under.Range = 60
		under.Shadows = false
		under.Parent = glow
		if k % 2 == 1 and not (skipPier and skipPier(k)) then
			local head = startCf * CFrame.new(0, -6.6, -(k - 1) * 50)
			mesh(model, "DeckPierCap", head, nil, Enum.Material.Concrete)
			local top = head.Position.Y - 7
			local shaft = mesh(model, "DeckPierShaft", head * CFrame.new(0, -7, 0), nil, Enum.Material.Concrete)
			if shaft then
				local tall = top - (ground + 4)
				shaft.Size = Vector3.new(shaft.Size.X, tall, shaft.Size.Z)
				shaft.CFrame = CFrame.new(head.Position.X, ground + 4 + tall / 2, head.Position.Z) * head.Rotation
			end
			mesh(model, "DeckPierBase", CFrame.new(head.Position.X, ground, head.Position.Z) * head.Rotation, nil, Enum.Material.Concrete)
		end
		if k % 4 == 2 then
			for _, side in { -1, 1 } do
				local lamp = part(model, "DeckLamp", Vector3.new(0.5, 9, 0.5), cf * CFrame.new(side * 16.4, 7.5, 0), Color3.fromRGB(70, 72, 76), Enum.Material.Metal)
				lamp.CanCollide = false
				local head = part(model, "DeckLampHead", Vector3.new(2.4, 0.25, 0.9), cf * CFrame.new(side * 15.2, 12, 0), Color3.fromRGB(255, 196, 120), Enum.Material.Neon)
				head.CanCollide = false
				head.CastShadow = false
			end
		end
	end
	model.Parent = root
end
do
	-- one crossing over the first straight, and one running beside it
	local cross = frames[26].cf * CFrame.new(0, 44, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, 0, 400)
	viaduct("CrossViaduct", cross, 16, function(k)
		local z = (k - 1) * 50 - 400
		return math.abs(z) < DECK / 2 + 6 -- no column on the carriageway
	end)
	local beside = frames[12].cf * CFrame.new(DECK / 2 + 46, 30, 0)
	viaduct("SideViaduct", beside, 12)
end
root.Parent = workspace
print(string.format("[DevExpressway] loop of %d segments, %d parts, built in %.1f s (Studio-only look target)", #frames, count, os.clock() - started))

-- night, and the car onto the loop after deploy
if workspace:GetAttribute("DebugClock") == nil then
	workspace:SetAttribute("DebugClock", 21)
end
-- The game snaps a car that leaves its own road graph back to the nearest generated road. The loop is
-- not in that graph, so the check is switched off for this Studio-only playtest.
pcall(function()
	local VehicleService = require(game:GetService("ServerScriptService").Server.Services.VehicleService)
	VehicleService.validate = function() end
end)
local start = frames[3].cf * CFrame.new(MEDIAN / 2 + SHOULDER_IN + LANE * 1.5, 3.4, 0)
local vehicles = workspace:WaitForChild("Vehicles")
local function place(model)
	if not model:IsA("Model") or model:GetAttribute("OwnerUserId") == nil then
		return
	end
	if workspace:GetAttribute("DevSpawn") == "yard" then
		return -- DevYard puts the car into the spawn yard instead
	end
	task.wait(1.5)
	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId"))
	if owner then
		pcall(function()
			owner:RequestStreamAroundAsync(start.Position)
		end)
	end
	if model.Parent then
		model:PivotTo(start)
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

-- Look-target traffic: civilian shells of the delivered car body running the loop, one speed per lane.
-- They are anchored and only follow the centre line; real traffic is the game's own system.
task.spawn(function()
	local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 10)
	local folder = assets and assets:WaitForChild("vehicles", 10)
	local template = folder and folder:WaitForChild("sentinel", 5)
	if not template then
		return
	end
	local total, starts = 0, {}
	for i, f in frames do
		starts[i] = total
		total += f.len
	end
	local function poseAt(s, x, reverse)
		s %= total
		local lo, hi = 1, #frames
		while lo < hi do
			local mid = (lo + hi + 1) // 2
			if starts[mid] <= s then
				lo = mid
			else
				hi = mid - 1
			end
		end
		local f = frames[lo]
		local cf = f.cf * CFrame.new(x, 0, f.len / 2 - (s - starts[lo]))
		return if reverse then cf * CFrame.Angles(0, math.pi, 0) else cf
	end

	local PAINTS = {
		Color3.fromRGB(18, 19, 22), Color3.fromRGB(150, 152, 156), Color3.fromRGB(205, 206, 208), Color3.fromRGB(70, 12, 14),
		Color3.fromRGB(16, 30, 58), Color3.fromRGB(52, 54, 58), Color3.fromRGB(96, 98, 100), Color3.fromRGB(24, 44, 34),
	}
	local LAMPS = {
		TailL = { Color3.fromRGB(200, 22, 16), Enum.Material.Neon }, TailR = { Color3.fromRGB(200, 22, 16), Enum.Material.Neon },
		BrakeL = { Color3.fromRGB(96, 14, 14), Enum.Material.SmoothPlastic }, BrakeR = { Color3.fromRGB(96, 14, 14), Enum.Material.SmoothPlastic },
		HeadL = { Color3.fromRGB(255, 248, 235), Enum.Material.Neon }, HeadR = { Color3.fromRGB(255, 248, 235), Enum.Material.Neon },
	}
	local traffic = Instance.new("Model")
	traffic.Name = "DevTraffic"
	local function shell(paint)
		local model = Instance.new("Model")
		model.Name = "Civilian"
		local rootPart = Instance.new("Part")
		rootPart.Name = "Root"
		rootPart.Size = Vector3.new(6.6, 4.2, 18.4)
		rootPart.Transparency = 1
		rootPart.Anchored = true
		rootPart.CFrame = CFrame.new(0, 2.6, 0)
		rootPart.Parent = model
		local function add(src, cf)
			local p = src:Clone()
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CFrame = cf
			local w = Instance.new("WeldConstraint")
			w.Part0 = rootPart
			w.Part1 = p
			w.Parent = p
			p.Parent = model
			return p
		end
		for _, src in template:GetChildren() do
			if src:IsA("MeshPart") then
				local name = src.Name
				if name == "Body" or string.sub(name, 1, 5) == "Body_" then
					local p = add(src, src.CFrame)
					p.Color = paint
					p.Reflectance = 0.12
				elseif name == "Glass" then
					local p = add(src, src.CFrame)
					p.Color = Color3.fromRGB(16, 20, 26)
					p.Transparency = 0.25
				elseif name == "Trim" then
					add(src, src.CFrame)
				elseif LAMPS[name] then
					local p = add(src, src.CFrame)
					p.Color = LAMPS[name][1]
					p.Material = LAMPS[name][2]
				elseif name == "Wheel" then
					for _, w in { "WheelFL", "WheelFR", "WheelRL", "WheelRR" } do
						local e = template:FindFirstChild(w)
						if e then
							local left = string.sub(w, 7, 7) == "L"
							add(src, CFrame.new(e.Position) * (if left then CFrame.Angles(0, math.pi, 0) else CFrame.identity))
						end
					end
				end
			end
		end
		model.PrimaryPart = rootPart
		return model
	end

	local cars = {}
	local SPEEDS = { 150, 125, 100 } -- studs per second by lane, fast lane next to the median (94, 78, 63 mph)
	for dir = 1, 2 do
		for lane = 1, LANES do
			local s = rng:NextNumber(0, 400)
			while s < total - 300 do
				local model = shell(PAINTS[rng:NextInteger(1, #PAINTS)])
				model.Parent = traffic
				table.insert(cars, {
					root = model.PrimaryPart,
					s = s,
					x = (if dir == 1 then 1 else -1) * (MEDIAN / 2 + SHOULDER_IN + LANE * (lane - 0.5)),
					v = SPEEDS[lane] * (if dir == 1 then 1 else -1),
					reverse = dir == 2,
				})
				s += rng:NextNumber(520, 1500)
			end
		end
		task.wait()
	end
	traffic.Parent = root
	print(string.format("[DevExpressway] %d traffic shells on the loop", #cars))
	local lift = CFrame.new(0, 2.6, 0)
	RunService.Heartbeat:Connect(function(dt)
		for _, car in cars do
			car.s += car.v * dt
			car.root.CFrame = poseAt(car.s, car.x, car.reverse) * lift
		end
	end)
end)
