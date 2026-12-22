--!strict
--[[
	DailyUiController — the DAILY ORDERS page, one click from the menu (the
	DAILY link, whose badge counts finished unclaimed orders):

		today's three orders with progress, rewards and CLAIM (ClaimDaily)
		NEW ORDERS IN hh:mm:ss to the next UTC midnight, from the server clock
		the duty streak with seven day pips and what each day pays

	Writes only on change; the timer label at most once a second while open.

		DailyUiController.open(onClose?) / .close() / .isOpen()
		DailyUiController.claim(index)   -- what CLAIM calls (yields in its own thread)
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Daily = require(Shared.Progression.Daily)
local DailyChallenges = require(Shared.Config.DailyChallenges)
local Net = require(Shared.Core.Net)
local Rewards = require(Shared.Progression.Rewards)
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local DailyViews = require(UI.DailyViews)
local Format = require(UI.Format)
local Icons = require(UI.Icons)
local MenuViews = require(UI.MenuViews)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)

local DailyUiController = { Priority = 85 }

local Color = Theme.Color

local gui: ScreenGui? = nil
local shell: MenuViews.Shell? = nil
local view: DailyViews.View? = nil
local isOpen = false
local onCloseCallback: (() -> ())? = nil
local iconKinds: { string } = {}
local lastSecond = -1
local claiming: { [number]: boolean } = {}

-- Seconds until the orders roll over (server clock, UTC midnight).
function DailyUiController.secondsLeft(): number
	return Daily.secondsUntilRollover(workspace:GetServerTimeNow())
end

local function renderTimer()
	local v = view
	if not v then
		return
	end
	local left = math.floor(DailyUiController.secondsLeft())
	if left ~= lastSecond then
		lastSecond = left
		v.timer.Text = "NEW ORDERS IN  " .. DailyViews.clock(left)
	end
end

local function renderCard(index: number, card: DailyViews.Card, challenge: Types.DailyChallenge?)
	card.frame.Visible = challenge ~= nil
	if not challenge then
		return
	end
	local template = DailyChallenges.get(challenge.id)
	local text, color = DailyViews.bucketStyle(if template then template.bucket else nil)
	card.pill.Text = text
	card.pill.BackgroundColor3 = color
	local kind = DailyViews.iconFor(if template then template.event else nil)
	if iconKinds[index] ~= kind then
		iconKinds[index] = kind
		card.icon:Destroy()
		card.icon = Icons.make(kind, {
			Name = "Icon",
			size = 30,
			color = Color.White,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = card.iconHolder,
		})
	end
	card.title.Text = DailyChallenges.describe(challenge.id, challenge.goal)
	local done = challenge.progress >= challenge.goal
	local fraction = if challenge.goal > 0 then challenge.progress / challenge.goal else 0
	card.bar.set(fraction, if done then Color.Money else Color.Progress)
	card.progress.Text = string.format(
		"%s / %s",
		Format.thousands(math.min(challenge.progress, challenge.goal)),
		Format.thousands(challenge.goal)
	)
	card.credits.Text = Format.plusCredits(challenge.rewardCredits)
	card.xp.Text = Format.plusXp(challenge.rewardXp)
	card.claim.Visible = done and not challenge.claimed
	card.claim.Active = not claiming[index]
	card.stamp.Visible = challenge.claimed
	-- a claimed card steps back
	card.frame.BackgroundTransparency = if challenge.claimed then 0.45 else Theme.Transparency.Panel
end

local function renderStreak(profile: Types.PublicProfile)
	local v = view
	if not v then
		return
	end
	local streak = profile.daily.streak
	v.streakTitle.Text = if streak > 0
		then string.format("DUTY STREAK  %d DAY%s", streak, if streak == 1 then "" else "S")
		else "DUTY STREAK"
	v.streakNext.Text =
		string.format("Report for duty tomorrow: %s", Format.plusCredits(Rewards.streak(streak + 1, profile.rank)))
	local today = math.clamp(streak, 0, DailyViews.STREAK_DAYS)
	for day, pip in v.pips do
		pip.pay.Text = Format.plusCredits(Rewards.streak(day, profile.rank))
		local reached = day <= today
		local current = day == today
		pip.frame.BackgroundColor3 = if current
			then Color.ProgressDeep
			elseif reached then Color.PanelHover
			else Color.Panel
		pip.frame.BackgroundTransparency = if reached then 0 else 0.3
		pip.day.TextColor3 = if reached then Color.White else Color.TextDim
	end
end

-- Redraws the page from the profile.
function DailyUiController.refresh()
	local v = view
	local profile = ProfileController.get()
	if not v or not profile then
		return
	end
	for index, card in v.cards do
		renderCard(index, card, profile.daily.challenges[index])
	end
	renderStreak(profile)
	renderTimer()
end

-- Claims order `index` (ClaimDaily). Runs the call in its own thread.
function DailyUiController.claim(index: number)
	if claiming[index] then
		return
	end
	claiming[index] = true
	DailyUiController.refresh()
	task.spawn(function()
		local ok, accepted = Net.call("ClaimDaily", index)
		claiming[index] = nil
		AudioController.playUi(if ok and accepted == true then "reward" else "error")
		DailyUiController.refresh()
	end)
end

local function firstFocus(): GuiObject?
	local v = view
	if v then
		for _, card in v.cards do
			if card.frame.Visible and card.claim.Visible then
				return card.claim
			end
		end
	end
	local page = shell
	return if page then page.back else nil
end

function DailyUiController.isOpen(): boolean
	return isOpen
end

-- The built page (tests).
function DailyUiController.getView(): DailyViews.View?
	return view
end

function DailyUiController.open(onClose: (() -> ())?)
	local screen = gui
	if not screen then
		return
	end
	onCloseCallback = onClose
	isOpen = true
	screen.Enabled = true
	lastSecond = -1
	DailyUiController.refresh()
	if InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = firstFocus()
	end
end

function DailyUiController.close()
	local screen = gui
	if screen and isOpen then
		isOpen = false
		screen.Enabled = false
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(screen) then
			GuiService.SelectedObject = nil
		end
	end
end

function DailyUiController.Init(_self: any)
	local screen, root = Components.screen("Daily", { order = 52, enabled = false })
	gui = screen
	local page = MenuViews.screenShell(root, "DailyPage", "DAILY ORDERS")
	page.frame.Visible = true
	shell = page
	view = DailyViews.build(page.frame, page.content)
end

function DailyUiController.Start(_self: any)
	local page = shell :: MenuViews.Shell
	local v = view :: DailyViews.View
	page.back.Activated:Connect(function()
		DailyUiController.close()
		local callback = onCloseCallback
		if callback then
			callback()
		end
	end)
	for index, card in v.cards do
		card.claim.Activated:Connect(function()
			DailyUiController.claim(index)
		end)
	end
	ProfileController.Changed:Connect(function()
		if isOpen then
			DailyUiController.refresh()
		end
	end)
	RunService.PreRender:Connect(function()
		if isOpen then
			renderTimer()
		end
	end)
end

return DailyUiController
