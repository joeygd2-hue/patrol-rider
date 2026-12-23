--!strict
--[[
	LoadingScreen — the first thing a player sees (ReplicatedFirst), replacing
	Roblox's default loading screen until the main menu's picture is complete:

		the lap       a lap of the expressway as a line on black. The progress
		              is one lap of it: the driven part is white, a patrol dot
		              (red / blue) is at its end. The lap starts and ends at the
		              start lot, where the player will stand.
		percent, status   inside the loop: how far, and what is loading
		name, tip     bottom left

	Stages, each ending on an event (never a fixed delay) or its timeout so
	the screen can never hang:

		1  game assets          game:IsLoaded()
		2  shared code          ReplicatedStorage.Shared
		3  the expressway       the server's WorldReady, moved by its real
		                        WorldProgress (GameConfig.WorldAttributes)
		4  the first picture    the client sets the LocalPlayer attribute
		                        PatrolriderUiReady when the menu, the car and
		                        the road around it stand (UI/SceneReady)

	Self-contained on purpose: ReplicatedFirst runs before the rest of the
	game replicates, so names, colours and the loop's shape are repeated here
	(tests/specs/ui/LoadingScreen compares them with the game's own).

	Project entry (default.project.json, under "tree"):
		"ReplicatedFirst": { "$className": "ReplicatedFirst", "Loading": { "$path": "src/first" } }
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local READY_ATTRIBUTE = "PatrolriderUiReady"
local WORLD_PROGRESS = "WorldProgress"
local WORLD_READY = "WorldReady"

-- Stage table: status text, share of the lap when done, timeout in seconds.
local STAGES = {
	{ text = "Connecting", share = 0.12, timeout = 20 },
	{ text = "Loading the game", share = 0.2, timeout = 10 },
	{ text = "Building the expressway", share = 0.75, timeout = 35 },
	{ text = "Bringing your car round", share = 1, timeout = 20 },
}

local TIPS = {
	"Lights and siren make traffic pull over, and your Focus meter fills faster.",
	"Close passes during a pursuit raise the arrest multiplier. A collision resets it.",
	"Lock the radar on a speeder, then verify the reading to get paid.",
	"Warnings build Conduct faster than citations. High Conduct raises your duty pay.",
	"Lost the suspect? Drive to where you last saw them and start looking there.",
	"Squadmates on the same call each add a bonus to the payout.",
	"Daily orders reset at midnight UTC.",
	"Every rank raises your pay and unlocks faster cars.",
	"Fire the tracker dart just before the suspect gets out of sight.",
	"Paint, lightbar, wheels and plate: change them all in the garage.",
}
local TIP_SECONDS = 7

-- One lap of the map, equal steps from the start lot: down the Bay Route, round
-- the Inner Loop and back. x, z in tens of studs (World/Map/Layout).
-- stylua: ignore
local LOOP = {
	709, 449, 604, 518, 499, 588, 394, 658, 289, 728, 184, 798, 79, 867, -26, 938,
	-119, 1022, -211, 1109, -303, 1195, -395, 1281, -487, 1368, -576, 1456, -627, 1570, -731, 1612,
	-774, 1504, -757, 1380, -747, 1254, -744, 1129, -800, 1016, -798, 891, -789, 765, -781, 639,
	-742, 520, -694, 404, -646, 287, -632, 164, -634, 38, -634, -88, -697, -160, -818, -152,
	-927, -199, -1047, -227, -1170, -253, -1237, -351, -1195, -468, -1168, -591, -1143, -714, -1069, -816,
	-976, -898, -876, -967, -825, -1081, -896, -1182, -980, -1270, -979, -1393, -955, -1517, -872, -1590,
	-749, -1602, -636, -1658, -513, -1663, -395, -1629, -284, -1575, -176, -1517, -114, -1408, 7, -1379,
	103, -1345, 50, -1231, 55, -1156, 180, -1164, 285, -1232, 397, -1246, 488, -1164, 601, -1107,
	667, -1007, 775, -951, 898, -925, 971, -847, 986, -724, 987, -598, 1025, -479, 1087, -370,
	1163, -270, 1186, -146, 1201, -21, 1208, 104, 1153, 214, 1041, 271, 924, 318, 814, 379,
}

local MIDDLE_X, MIDDLE_Z = -14, -26
local HALF_X, HALF_Z = 1223, 1638
local STEPS = #LOOP / 2

-- Look.
local BACK = Color3.fromRGB(7, 9, 12)
local TEXT = Color3.fromRGB(244, 246, 248)
local TEXT_DIM = Color3.fromRGB(150, 158, 170)
local ROAD = Color3.fromRGB(44, 50, 60) -- not driven yet
local RED = Color3.fromRGB(255, 48, 60)
local BLUE = Color3.fromRGB(52, 124, 255)
local FLASH = 0.45 -- seconds per colour of the patrol dot
local function family(name: string): string
	return "rbxasset://fonts/families/" .. name .. ".json"
end
local BRAND = Font.new(family("Montserrat"), Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local NUMBER = Font.new(family("BuilderSans"), Enum.FontWeight.ExtraBold)
local BODY = Font.new(family("BuilderSans"), Enum.FontWeight.Medium)

local LoadingScreen = {}

local function make(className: string, props: { [string]: any }): any
	local instance = Instance.new(className)
	local parent = props.Parent
	for key, value in props do
		if key ~= "Parent" then
			(instance :: any)[key] = value
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

export type View = {
	gui: ScreenGui,
	backdrop: Frame,
	road: { Frame }, -- the loop's pieces in driving order
	dot: Frame,
	percent: TextLabel,
	status: TextLabel,
	tip: TextLabel,
}

-- Point of the loop after `share` (0..1) of the lap, 0..1 across the drawing. Pure.
function LoadingScreen.point(share: number): Vector2
	local at = math.clamp(share, 0, 1) * STEPS
	local index = math.floor(at)
	local t = at - index
	local a, b = index % STEPS, (index + 1) % STEPS
	local x = LOOP[a * 2 + 1] * (1 - t) + LOOP[b * 2 + 1] * t
	local z = LOOP[a * 2 + 2] * (1 - t) + LOOP[b * 2 + 2] * t
	return Vector2.new(((x - MIDDLE_X) / HALF_X + 1) / 2, ((z - MIDDLE_Z) / HALF_Z + 1) / 2)
end

local function label(parent: Instance, name: string, text: string, font: Font, size: number, props: { [string]: any })
	props.Name = name
	props.BackgroundTransparency = 1
	props.Text = text
	props.FontFace = font
	props.TextSize = size
	props.AutoLocalize = false
	props.Parent = parent
	return make("TextLabel", props)
end

-- Scale of the 1280 x 720 page on a screen of `size` pixels. Pure.
function LoadingScreen.scaleFor(size: Vector2): number
	if size.X < 100 or size.Y < 100 then
		return 1 -- not known yet
	end
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.5, 2.5)
end

-- Builds the screen under `parent` (the PlayerGui).
function LoadingScreen.build(parent: Instance?, tipIndex: number): View
	local gui = make("ScreenGui", {
		Name = "PatrolriderLoading",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1000,
	})
	local backdrop = make("Frame", {
		Name = "Backdrop",
		BackgroundColor3 = BACK,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Active = true, -- no clicks reach the menu being set up behind it
		Parent = gui,
	})
	-- everything below is laid out on 1280 x 720 and scaled to the screen
	local page = make("Frame", { Name = "Page", BackgroundTransparency = 1, Parent = backdrop })
	local uiScale = make("UIScale", { Parent = page })
	local camera = workspace.CurrentCamera
	local function fit()
		local scale = LoadingScreen.scaleFor(if camera then camera.ViewportSize else Vector2.zero)
		uiScale.Scale = scale
		page.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	fit()
	if camera then -- its size is only known once the first frame is drawn
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end

	local map = make("Frame", {
		Name = "Lap",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -80, 0, 72),
		Size = UDim2.fromOffset(500 * HALF_X / HALF_Z, 500),
		Parent = page,
	})
	local road: { Frame } = {}
	for index = 1, STEPS do
		local a, b = LoadingScreen.point((index - 1) / STEPS), LoadingScreen.point(index / STEPS)
		local dx, dy = (b.X - a.X), (b.Y - a.Y) * HALF_Z / HALF_X
		road[index] = make("Frame", {
			Name = "Road",
			BackgroundColor3 = ROAD,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale((a.X + b.X) / 2, (a.Y + b.Y) / 2),
			Size = UDim2.new(math.sqrt(dx * dx + dy * dy), 1, 0, 5),
			Rotation = math.deg(math.atan2(dy, dx)),
			Parent = map,
		})
	end
	local first = LoadingScreen.point(0)
	local dot = make("Frame", {
		Name = "Patrol",
		BackgroundColor3 = BLUE,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(first.X, first.Y),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 2,
		Parent = map,
	})
	make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = dot })
	local percent = label(map, "Percent", "0", NUMBER, 104, {
		TextColor3 = TEXT,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.fromOffset(320, 124),
	})
	local status = label(map, "Status", STAGES[1].text, BODY, 22, {
		TextColor3 = TEXT_DIM,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.46, 54),
		Size = UDim2.fromOffset(420, 28),
	})

	label(page, "Logo", "PATROLRIDER", BRAND, 66, {
		TextColor3 = TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 76, 1, -112),
		Size = UDim2.fromOffset(700, 84),
	})
	local tip = label(page, "Tip", TIPS[((tipIndex - 1) % #TIPS) + 1], BODY, 20, {
		TextColor3 = TEXT_DIM,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 80, 1, -52),
		Size = UDim2.new(1, -160, 0, 50),
	})
	if parent then
		gui.Parent = parent
	end
	return { gui = gui, backdrop = backdrop, road = road, dot = dot, percent = percent, status = status, tip = tip }
end

-- Draws `share` (0..1) of the lap. `now` (seconds) flashes the patrol dot.
function LoadingScreen.draw(view: View, share: number, now: number)
	local value = math.clamp(share, 0, 1)
	for index, piece in view.road do
		piece.BackgroundColor3 = if (index - 0.5) / STEPS <= value then TEXT else ROAD
	end
	local at = LoadingScreen.point(value)
	view.dot.Position = UDim2.fromScale(at.X, at.Y)
	view.dot.BackgroundColor3 = if now % (2 * FLASH) < FLASH then BLUE else RED
	view.percent.Text = tostring(math.floor(value * 100 + 0.5))
end

-- Share of the lap in stage `index` (1-based) after `elapsed` seconds in it.
-- `real` (0..1), when the stage can be measured, sets it; otherwise it eases
-- towards the stage's end. Never reaches the end before the stage does. Pure.
function LoadingScreen.progress(index: number, elapsed: number, real: number?): number
	local from = if index > 1 then STAGES[index - 1].share else 0
	local to = STAGES[index].share
	local part = if real then math.clamp(real, 0, 1) else 1 - math.exp(-elapsed / 4)
	return from + (to - from) * 0.95 * part
end

local function done(index: number, player: Player?): boolean
	if index == 1 then
		return game:IsLoaded()
	elseif index == 2 then
		return ReplicatedStorage:FindFirstChild("Shared") ~= nil
	elseif index == 3 then
		return workspace:GetAttribute(WORLD_READY) == true
	end
	return player ~= nil and player:GetAttribute(READY_ATTRIBUTE) == true
end

-- The server's build progress, for the stage that waits for it.
local function measured(index: number): number?
	local value = if index == 3 then workspace:GetAttribute(WORLD_PROGRESS) else nil
	return if type(value) == "number" then value else nil
end

-- Runs the stages, then fades out and removes the screen. Yields.
function LoadingScreen.run(view: View, player: Player?, tipIndex: number?)
	local began, shown, tip = os.clock(), 0, tipIndex or 1
	local nextTip = began + TIP_SECONDS
	local function step(goal: number)
		local now = os.clock()
		shown = math.max(shown, shown + (goal - shown) * 0.2) -- glides, never back
		LoadingScreen.draw(view, shown, now - began)
		if now >= nextTip then
			nextTip = now + TIP_SECONDS
			tip += 1
			view.tip.Text = TIPS[((tip - 1) % #TIPS) + 1]
		end
		task.wait(0.05)
	end
	for index, stage in STAGES do
		view.status.Text = stage.text
		local started = os.clock()
		while not done(index, player) and os.clock() - started < stage.timeout do
			step(LoadingScreen.progress(index, os.clock() - started, measured(index)))
		end
	end
	for _ = 1, 8 do
		step(1.05) -- drives the rest of the lap
	end
	LoadingScreen.draw(view, 1, 0)
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, item in view.gui:GetDescendants() do
		if item:IsA("TextLabel") then
			TweenService:Create(item, info, { TextTransparency = 1 }):Play()
		elseif item:IsA("Frame") then
			TweenService:Create(item, info, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.wait(0.65)
	view.gui:Destroy()
end

LoadingScreen.STAGES = STAGES
LoadingScreen.TIPS = TIPS
LoadingScreen.READY_ATTRIBUTE = READY_ATTRIBUTE
LoadingScreen.WORLD_PROGRESS = WORLD_PROGRESS
LoadingScreen.WORLD_READY = WORLD_READY
LoadingScreen.LOOP = LOOP

-- Entry: as a LocalScript in ReplicatedFirst (not when required by a test).
if script:IsA("LocalScript") then
	local player = Players.LocalPlayer
	local playerGui = player and player:WaitForChild("PlayerGui")
	local tip = math.random(1, #TIPS)
	local view = LoadingScreen.build(playerGui, tip)
	pcall(function()
		ReplicatedFirst:RemoveDefaultLoadingScreen()
	end)
	LoadingScreen.run(view, player, tip)
end

return LoadingScreen
