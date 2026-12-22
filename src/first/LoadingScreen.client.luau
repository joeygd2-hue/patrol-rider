--!strict
--[[
	LoadingScreen — the first thing a player sees (ReplicatedFirst), replacing
	Roblox's default loading screen until the main menu is up:

		logo         PATROLRIDER in heavy italic with a chrome gradient over
		             the red | white | blue lightbar stripe
		tip          "DID YOU KNOW?" + one tip about the game
		progress     a thin lime bar that always creeps forward
		status line  says what is loading right now (it changes per stage)

	Stages, each ending on an event (never a fixed delay) or its timeout so
	the screen can never hang:

		1  game assets          game:IsLoaded()
		2  shared code          ReplicatedStorage.Shared
		3  the city             Workspace.World
		4  your shift           the client sets the LocalPlayer attribute
		                        PatrolriderUiReady when its menu (or HUD) is up

	Self-contained on purpose: ReplicatedFirst runs before the rest of the
	game replicates, so the look values below repeat a few of
	client/UI/Theme's (keep them in step when the theme changes).

	Project entry (default.project.json, under "tree"):
		"ReplicatedFirst": { "$className": "ReplicatedFirst", "Loading": { "$path": "src/first" } }
]]

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local READY_ATTRIBUTE = "PatrolriderUiReady"
local WORLD_FOLDER = "World" -- GameConfig.Folders.World

-- Stage table: status text, share of the bar when done, timeout in seconds.
local STAGES = {
	{ text = "Connecting to Meridian dispatch...", share = 0.25, timeout = 20 },
	{ text = "Loading patrol systems...", share = 0.45, timeout = 15 },
	{ text = "Building the Meridian highway network...", share = 0.8, timeout = 25 },
	{ text = "Starting your shift...", share = 1, timeout = 20 },
}

local TIPS = {
	"Code 3 means lights and siren: traffic pulls over and your Focus meter fills faster.",
	"Clean passes close to traffic during a pursuit build the arrest multiplier. A collision resets it.",
	"Lock the radar on a speeder, then verify the reading for credits and XP.",
	"A warning builds Conduct faster than a citation. High Conduct raises your duty pay.",
	"Losing sight of the suspect starts a search: drive to the last known position.",
	"Join a squad: every squadmate on the same incident adds a bonus to the payout.",
	"Daily orders reset at midnight UTC. Keep your duty streak for extra credits.",
	"Each rank raises your pay grade and unlocks faster cars in the motor pool.",
	"Use the tracker dart when the suspect is about to break line of sight.",
	"Customize your cruiser's livery, lightbar and plate in the garage.",
}

-- Look (see client/UI/Theme).
local NAVY = Color3.fromRGB(10, 14, 24)
local BLACK = Color3.fromRGB(2, 3, 6)
local TEXT = Color3.fromRGB(244, 247, 252)
local TEXT_DIM = Color3.fromRGB(170, 182, 200)
local GO = Color3.fromRGB(150, 234, 52)
local TRACK = Color3.fromRGB(44, 52, 68)
local RED = Color3.fromRGB(255, 40, 64)
local BLUE = Color3.fromRGB(40, 116, 255)
local function family(name: string): string
	return "rbxasset://fonts/families/" .. name .. ".json"
end
local BRAND = Font.new(family("Montserrat"), Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local HEADING = Font.new(family("Montserrat"), Enum.FontWeight.Bold, Enum.FontStyle.Italic)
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
	fill: Frame,
	status: TextLabel,
	tip: TextLabel,
	percent: TextLabel,
}

-- Builds the screen under `parent` (the PlayerGui). Pure construction.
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
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(NAVY, BLACK), Parent = backdrop })

	-- centre block, scaled to the screen's short side (480 px tall design)
	local block = make("Frame", {
		Name = "Block",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(900, 480),
		Parent = backdrop,
	})
	make("UIAspectRatioConstraint", { AspectRatio = 900 / 480, Parent = block })
	make("UISizeConstraint", { MaxSize = Vector2.new(900, 480), Parent = block })
	local title = make("TextLabel", {
		Name = "Logo",
		BackgroundTransparency = 1,
		Text = "PATROLRIDER",
		FontFace = BRAND,
		TextScaled = true,
		TextColor3 = TEXT,
		AutoLocalize = false,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.18),
		Size = UDim2.fromScale(1, 0.22),
		Parent = block,
	})
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(214, 222, 236)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(108, 120, 144)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(236, 242, 250)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 162, 186)),
		}),
		Parent = title,
	})
	local stripe = make("Frame", {
		Name = "Stripe",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.new(0.5, 0, 0, 4),
		Parent = block,
	})
	make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, RED),
			ColorSequenceKeypoint.new(0.45, RED),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.55, BLUE),
			ColorSequenceKeypoint.new(1, BLUE),
		}),
		Parent = stripe,
	})
	make("TextLabel", {
		Name = "Department",
		BackgroundTransparency = 1,
		Text = "MERIDIAN HIGHWAY PATROL",
		FontFace = HEADING,
		TextSize = 18,
		TextColor3 = TEXT_DIM,
		AutoLocalize = false,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.new(1, 0, 0, 24),
		Parent = block,
	})

	-- bottom: tip, bar, status
	local bottom = make("Frame", {
		Name = "Bottom",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -48),
		Size = UDim2.new(0.6, 0, 0, 96),
		Parent = backdrop,
	})
	make("UISizeConstraint", { MinSize = Vector2.new(300, 96), MaxSize = Vector2.new(820, 96), Parent = bottom })
	local tip = make("TextLabel", {
		Name = "Tip",
		BackgroundTransparency = 1,
		RichText = true,
		Text = '<font color="#96EA34">DID YOU KNOW?</font>  ' .. TIPS[((tipIndex - 1) % #TIPS) + 1],
		FontFace = BODY,
		TextSize = 17,
		TextWrapped = true,
		TextColor3 = TEXT,
		AutoLocalize = false,
		Size = UDim2.new(1, 0, 0, 44),
		Parent = bottom,
	})
	local track = make("Frame", {
		Name = "Track",
		BackgroundColor3 = TRACK,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 54),
		Size = UDim2.new(1, 0, 0, 4),
		Parent = bottom,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 2), Parent = track })
	local fill = make("Frame", {
		Name = "Fill",
		BackgroundColor3 = GO,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1),
		Parent = track,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 2), Parent = fill })
	local status = make("TextLabel", {
		Name = "Status",
		BackgroundTransparency = 1,
		Text = STAGES[1].text,
		FontFace = BODY,
		TextSize = 15,
		TextColor3 = TEXT_DIM,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoLocalize = false,
		Position = UDim2.fromOffset(0, 66),
		Size = UDim2.new(1, -60, 0, 22),
		Parent = bottom,
	})
	local percent = make("TextLabel", {
		Name = "Percent",
		BackgroundTransparency = 1,
		Text = "0%",
		FontFace = BODY,
		TextSize = 15,
		TextColor3 = TEXT_DIM,
		TextXAlignment = Enum.TextXAlignment.Right,
		AutoLocalize = false,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 66),
		Size = UDim2.fromOffset(60, 22),
		Parent = bottom,
	})
	if parent then
		gui.Parent = parent
	end
	return { gui = gui, backdrop = backdrop, fill = fill, status = status, tip = tip, percent = percent }
end

-- Bar share for stage `index` (1-based) after `elapsed` seconds in it: eases
-- towards the stage's end without reaching it, so the bar never stops. Pure.
function LoadingScreen.progress(index: number, elapsed: number): number
	local from = if index > 1 then STAGES[index - 1].share else 0
	local to = STAGES[index].share
	local eased = 1 - math.exp(-elapsed / 4)
	return from + (to - from) * 0.9 * eased
end

local function done(index: number, player: Player?): boolean
	if index == 1 then
		return game:IsLoaded()
	elseif index == 2 then
		return ReplicatedStorage:FindFirstChild("Shared") ~= nil
	elseif index == 3 then
		return workspace:FindFirstChild(WORLD_FOLDER) ~= nil
	end
	return player ~= nil and player:GetAttribute(READY_ATTRIBUTE) == true
end

-- Runs the stages, then fades out and removes the screen. Yields.
function LoadingScreen.run(view: View, player: Player?)
	local function show(share: number)
		view.fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
		view.percent.Text = tostring(math.floor(math.clamp(share, 0, 1) * 100 + 0.5)) .. "%"
	end
	for index, stage in STAGES do
		view.status.Text = stage.text
		local started = os.clock()
		while not done(index, player) and os.clock() - started < stage.timeout do
			show(LoadingScreen.progress(index, os.clock() - started))
			task.wait(0.05)
		end
		show(stage.share)
	end
	view.status.Text = "Ready."
	local info = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, item in view.gui:GetDescendants() do
		if item:IsA("TextLabel") then
			TweenService:Create(item, info, { TextTransparency = 1 }):Play()
		elseif item:IsA("Frame") then
			TweenService:Create(item, info, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.wait(0.5)
	view.gui:Destroy()
end

LoadingScreen.STAGES = STAGES
LoadingScreen.TIPS = TIPS
LoadingScreen.READY_ATTRIBUTE = READY_ATTRIBUTE

-- Entry: as a LocalScript in ReplicatedFirst (not when required by a test).
if script:IsA("LocalScript") then
	local player = Players.LocalPlayer
	local playerGui = player and player:WaitForChild("PlayerGui")
	local view = LoadingScreen.build(playerGui, math.random(1, #TIPS))
	pcall(function()
		ReplicatedFirst:RemoveDefaultLoadingScreen()
	end)
	LoadingScreen.run(view, player)
end

return LoadingScreen
