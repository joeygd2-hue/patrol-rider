--!strict
--[[
	PursuitUiController — the pursuit HUD (top centre, only during a stop or
	pursuit) and the end-of-incident reward card.

		header       PURSUIT / TRAFFIC STOP, level pips, elapsed, air and unit chips
		Resolve      the suspect's remaining resolve (shared by every unit)
		gap meter    visual contact: solid (green -> amber with distance), grace
		             (amber, LOSING SUSPECT + seconds) and search (red, SEARCHING)
		move         what the suspect is about to do (amber), is doing (red), or
		             that it lost control (green: close in)
		Arrest ring  opens when Resolve is low enough; fills while boxed in
		secure       standstill confirm prompt (pursuit) or warning / citation (stop)
		gadgets      Pulse Disabler and Tracker Dart with cooldown rings (tap or key)
		combo        Precision toasts centre-low with the combo count and multiplier
		reward card  RewardSummary lines appearing one by one, total, grade letter,
		             rank-up flourish; an "Adjustments" line keeps the card summing
		             to the server's total

	Reads PursuitController (smoothed HUD, gadgets, Toast, Ended) and calls its
	actions. Bars update at BAR_HZ, text at TEXT_HZ, write-on-change.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local Motion = require(UI.Motion)
local PursuitViews = require(UI.PursuitViews)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)
local PursuitController = require(script.Parent.PursuitController)

local PursuitUiController = { Priority = 74 }

PursuitUiController.BAR_HZ = 30
PursuitUiController.TEXT_HZ = 10
PursuitUiController.COMBO_SECONDS = 1.8
PursuitUiController.REWARD_SECONDS = 12
PursuitUiController.LINE_DELAY = 0.14

local Color = Theme.Color

export type RewardLine = { label: string, credits: number, xp: number }

local panel: PursuitViews.Panel? = nil
local arrest: PursuitViews.Arrest? = nil
local secure: PursuitViews.Secure? = nil
local gadgetFrame: Frame? = nil
local gadgetSlots: { PursuitViews.GadgetSlot } = {}
local combo: PursuitViews.Combo? = nil
local reward: PursuitViews.RewardCard? = nil

local barTimer, textTimer = 0, 0
local comboUntil = 0
local rewardUntil = 0
local rewardToken = 0
local lastVisual = "solid"
local lastMove = ""
local stopPulse: (() -> ())? = nil

local AIR_TEXT: { [string]: string } = {
	enroute = "AIR EN ROUTE",
	overhead = "AIR OVERHEAD",
	holding = "AIR HOLDING",
	searching = "AIR SEARCHING",
}

-- Call-outs of the suspect's moves. %s is the side.
local MOVE_TEXT: { [string]: string } = {
	run = "FLOORING IT",
	brake = "BRAKE CHECK",
	cut = "CUTTING %s",
	juke = "FAKE %s",
	swipe = "RAMMING %s",
	exit = "TAKING THE EXIT",
	slip = "LOST CONTROL  ·  CLOSE IN",
}

local GRADE_COLOR: { [string]: Color3 } = { S = Color.Gold, A = Color.Success, B = Color.Accent, C = Color.TextDim }

local function unit(): Format.SpeedUnit
	return Format.unit(ProfileController.getSetting("speedUnit"))
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function setVisible(item: GuiObject, visible: boolean)
	if item.Visible ~= visible then
		item.Visible = visible
	end
end

--------------------------------------------------------------------------
-- Reward card
--------------------------------------------------------------------------

-- The lines the card shows: the summary's lines (capped to the rows), plus
-- an "Adjustments" line when they do not add up to the totals. Pure.
function PursuitUiController.rewardLines(summary: Types.RewardSummary, rows: number?): { RewardLine }
	local limit = rows or PursuitViews.REWARD_ROWS
	local lines: { RewardLine } = {}
	local credits, xp = 0, 0
	for index, line in summary.lines do
		if index >= limit and #summary.lines > limit then
			break
		end
		table.insert(lines, { label = line.label, credits = line.credits, xp = line.xp })
		credits += line.credits
		xp += line.xp
	end
	local dc, dx = summary.totalCredits - credits, summary.totalXp - xp
	if math.abs(dc) >= 1 or math.abs(dx) >= 1 then
		table.insert(lines, { label = "Adjustments", credits = dc, xp = dx })
	end
	return lines
end

local function hideReward()
	local card = reward
	if card and card.frame.Visible then
		card.frame.Visible = false
	end
	rewardUntil = 0
end

-- Shows the end-of-incident card (PursuitController.Ended handler).
function PursuitUiController.showReward(summary: Types.RewardSummary)
	local card = reward
	if not card then
		return
	end
	rewardToken += 1
	local token = rewardToken
	local resolved = summary.result == "resolved" or summary.result == "completed"
	card.result.Text = if resolved then "CODE 4  ·  " .. string.upper(summary.result) else string.upper(summary.result)
	card.result.TextColor3 = if resolved then Theme.readable(Color.Gold) else Color.TextDim
	card.title.Text = string.upper(summary.title)
	local grade = summary.grade or ""
	card.grade.Text = grade
	card.grade.TextColor3 = Theme.readable(GRADE_COLOR[grade] or Color.Text)
	local lines = PursuitUiController.rewardLines(summary)
	for index, row in card.rows do
		local line = lines[index]
		row.frame.Visible = false
		if line then
			row.label.Text = line.label
			row.credits.Text = Format.plusCredits(line.credits)
			row.xp.Text = Format.plusXp(line.xp)
		end
	end
	card.totalCredits.Text = Format.plusCredits(summary.totalCredits)
	card.totalXp.Text = Format.plusXp(summary.totalXp)
	local promoted = summary.rankAfter > summary.rankBefore
	card.rankUp.Text = if promoted then "PROMOTED  ·  " .. string.upper(RankMath.title(summary.rankAfter)) else ""
	card.rankUp.Visible = false
	card.best.Visible = summary.newBest == true
	card.frame.Visible = true
	rewardUntil = os.clock() + PursuitUiController.REWARD_SECONDS
	AudioController.playUi(if resolved then "reward" else "toast")

	-- lines appear one after another (all at once with reduced motion)
	local function reveal(index: number)
		if token ~= rewardToken then
			return
		end
		local row = card.rows[index]
		if row and lines[index] then
			row.frame.Visible = true
		end
		if index >= #lines then
			if promoted then
				card.rankUp.Visible = true
				AudioController.playUi("rank")
			end
		end
	end
	if Motion.reduced() then
		for index = 1, math.max(#lines, 1) do
			reveal(index)
		end
	else
		for index = 1, math.max(#lines, 1) do
			task.delay(PursuitUiController.LINE_DELAY * index, reveal, index)
		end
	end
end

--------------------------------------------------------------------------
-- Live HUD
--------------------------------------------------------------------------

local function gapColor(hud: Types.PursuitHud): Color3
	local visual = hud.visual or "solid"
	if visual == "search" then
		return Color.Pursuit
	elseif visual == "grace" then
		return Color.Warning
	end
	return if (hud.gap or 0) > 0.6 then Color.Warning else Color.Success
end

local function updateBars(hud: Types.PursuitHud)
	local view = panel
	if not view then
		return
	end
	view.resolve.set(hud.resolve, if hud.arrestOpen then Color.Warning else Color.Pursuit)
	local gap = hud.gap or (if hud.inContact then 0 else 1)
	local visual = hud.visual or "solid"
	view.gap.set(if visual == "search" then 0 else 1 - gap, gapColor(hud))
	local ring = arrest
	if ring then
		setVisible(ring.frame, hud.arrestOpen == true)
		if hud.arrestOpen then
			ring.ring.set(hud.arrestProgress or 0)
		end
	end
	local prompt = secure
	if prompt and prompt.frame.Visible then
		prompt.progress.set(hud.secureProgress or 0)
	end
	local gadgets = PursuitController.getGadgets()
	for index, slot in gadgetSlots do
		local gadget = gadgets[index]
		if gadget then
			local color = if gadget.active then Color.Warning elseif gadget.ready then Color.Success else Color.Accent
			slot.ring.set(gadget.charge, color)
		end
	end
end

-- The call-out for this HUD state and its colour, or nil. Pure.
function PursuitUiController.moveCall(hud: Types.PursuitHud): (string?, Color3)
	local template = hud.move and MOVE_TEXT[hud.move]
	if not template or hud.mode == "stop" or (hud.visual or "solid") ~= "solid" then
		return nil, Color.Warning
	end
	local side = hud.moveSide or 0
	local text = string.gsub(template, "%%s", if side < 0 then "LEFT" else "RIGHT")
	if hud.move ~= "slip" and side ~= 0 then
		text = if side < 0 then "<<  " .. text else text .. "  >>"
	end
	if hud.move == "slip" then
		return text, Color.Success
	end
	return text, if hud.moveNow then Color.Pursuit else Color.Warning
end

local function updateMove(hud: Types.PursuitHud, view: PursuitViews.Panel)
	local text, color = PursuitUiController.moveCall(hud)
	setVisible(view.move, text ~= nil)
	if text then
		setText(view.moveLabel, text)
		view.move.BackgroundColor3 = color
	end
	local move = if text and hud.move then hud.move else ""
	if move ~= lastMove then
		lastMove = move
		if move == "slip" then
			AudioController.playUi("combo")
		elseif move ~= "" then
			AudioController.playUi("warning")
		end
	end
end

local function updateText(hud: Types.PursuitHud)
	local view = panel
	if not view then
		return
	end
	local stop = hud.mode == "stop"
	setText(view.mode, if stop then "TRAFFIC STOP" else "PURSUIT")
	view.mode.TextColor3 = Theme.readable(if stop then Color.Warning else Color.Pursuit)
	local level = hud.level or 1
	view.level.set(if stop then 0 else level, if level >= 3 then Color.Pursuit else Color.Warning)
	setVisible(view.level.frame, not stop)
	setText(view.levelLabel, if stop then "" else "L" .. tostring(level))
	setText(view.timer, Format.clock(hud.elapsed))
	local air = hud.air and AIR_TEXT[hud.air]
	setVisible(view.air.frame, air ~= nil)
	if air then
		view.air.set(air, Color.Accent)
	end
	local count = hud.unitsInContact
	view.units.set(string.format("%d IN CONTACT", count), if count > 0 then Color.Success else Color.TextDim)
	setText(view.resolveValue, Format.percent(hud.resolve))
	setText(view.resolveLabel, if hud.driver then hud.driver .. "  ·  RESOLVE" else "SUSPECT RESOLVE")
	updateMove(hud, view)

	local visual = hud.visual or "solid"
	setText(
		view.gapLabel,
		if visual == "search" then "SEARCHING" elseif visual == "grace" then "VISUAL LOST" else "VISUAL"
	)
	local speedUnit = unit()
	local gapText = if visual == "search"
		then ""
		else string.format(
			"%s  ·  %s %s",
			Format.distance(hud.distance, speedUnit),
			Format.speed(hud.suspectSpeed, speedUnit),
			Format.unitLabel(speedUnit)
		)
	setText(view.gapValue, gapText)

	-- LOSING SUSPECT / SEARCHING warning
	local warning = ""
	if visual == "grace" then
		warning = "LOSING SUSPECT" .. (if hud.escapeTimer then "  " .. Format.countdown(hud.escapeTimer) else "")
	elseif visual == "search" then
		warning = "SEARCHING  ·  " .. (if hud.escapeTimer then Format.clock(hud.escapeTimer) else "")
	end
	setText(view.warning, warning)
	setVisible(view.warning, warning ~= "")
	view.warning.TextColor3 = Theme.readable(if visual == "search" then Color.Pursuit else Color.Warning)
	if visual ~= lastVisual then
		if visual == "grace" then
			AudioController.playUi("warning")
		end
		if stopPulse then
			stopPulse()
			stopPulse = nil
		end
		if warning ~= "" then
			stopPulse = Motion.pulse(view.warning, "TextTransparency", 0.45, 0.8)
		end
		lastVisual = visual
	end
	local height = if view.move.Visible then 132 elseif warning ~= "" then 128 else 104
	view.frame.Size = UDim2.fromOffset(PursuitViews.WIDTH, height)

	-- secure prompt / stop conclusion
	local prompt = secure
	local canSecure = hud.canSecure == true
	if prompt then
		setVisible(prompt.frame, canSecure)
		if canSecure then
			setText(prompt.title, if stop then "TRAFFIC STOP  ·  CONCLUDE" else "SUSPECT STOPPED  ·  SECURE")
			setVisible(prompt.secondary, stop)
			Components.setButton(
				prompt.primary,
				if stop then "CITATION" else "SECURE",
				InputController.getBindingText("Secure")
			)
		end
	end

	-- gadget slots
	local frame = gadgetFrame
	if frame then
		setVisible(frame, not stop and not canSecure)
	end
	local gadgets = PursuitController.getGadgets()
	for index, slot in gadgetSlots do
		local gadget = gadgets[index]
		local state = ""
		if gadget then
			if gadget.active then
				state = if gadget.id == "dart" and hud.dartTimer then Format.clock(hud.dartTimer) else "LOCKING"
			elseif gadget.ready then
				state = "READY"
			elseif gadget.id == "dart" then
				state = "USED"
			else
				state = Format.percent(gadget.charge)
			end
		end
		setText(slot.state, state)
		slot.state.TextColor3 = if gadget and gadget.ready then Theme.readable(Color.Success) else Color.TextDim
		local key = InputController.getBindingText("Gadget" .. index)
		setText(slot.key, key)
		setVisible(slot.key.Parent :: Frame, key ~= "")
	end

	-- combo counter on the toast
	local toast = combo
	if toast and hud.combo and hud.combo > 1 then
		setText(toast.counter, string.format("x%d COMBO  ·  %.1fx PAYOUT", hud.combo, hud.multiplier or 1))
	end
	local ring = arrest
	if ring and hud.arrestOpen then
		setText(ring.value, Format.percent(hud.arrestProgress or 0))
	end
end

local function onToast(label: string, credits: number, xp: number)
	local toast = combo
	if not toast then
		return
	end
	toast.label.Text = string.upper(label)
	toast.amount.Text = Format.plusCredits(credits) .. "   " .. Format.plusXp(xp)
	local hud = PursuitController.getHud()
	toast.counter.Text = if hud
			and hud.combo
			and hud.combo > 1
		then string.format("x%d COMBO  ·  %.1fx PAYOUT", hud.combo, hud.multiplier or 1)
		else ""
	toast.frame.Visible = true
	toast.label.TextTransparency = 0
	comboUntil = os.clock() + PursuitUiController.COMBO_SECONDS
	AudioController.playUi("combo")
end

-- Immediate full update (tests and the Changed signal).
function PursuitUiController.refresh()
	local hud = PursuitController.getHud()
	local view = panel
	if not view then
		return
	end
	local active = hud ~= nil
	setVisible(view.frame, active)
	if not hud then
		local ring = arrest
		if ring then
			setVisible(ring.frame, false)
		end
		local prompt = secure
		if prompt then
			setVisible(prompt.frame, false)
		end
		local frame = gadgetFrame
		if frame then
			setVisible(frame, false)
		end
		if stopPulse then
			stopPulse()
			stopPulse = nil
		end
		lastVisual = "solid"
		lastMove = ""
		return
	end
	hideReward()
	updateText(hud)
	updateBars(hud)
end

-- Per-frame driver. `dt` seconds; does not yield.
function PursuitUiController.step(dt: number)
	local now = os.clock()
	local toast = combo
	if toast and toast.frame.Visible and now >= comboUntil then
		toast.frame.Visible = false
	end
	if rewardUntil > 0 and now >= rewardUntil then
		hideReward()
	end
	local hud = PursuitController.getHud()
	if not hud then
		return
	end
	barTimer += dt
	textTimer += dt
	if barTimer >= 1 / PursuitUiController.BAR_HZ then
		barTimer = 0
		updateBars(hud)
	end
	if textTimer >= 1 / PursuitUiController.TEXT_HZ then
		textTimer = 0
		updateText(hud)
	end
end

function PursuitUiController.Init(_self: any)
	local _, root = Components.screen("Pursuit", { order = 14 })
	panel = PursuitViews.panel(root)
	arrest = PursuitViews.arrest(root)
	secure = PursuitViews.secure(root)
	local frame, slots = PursuitViews.gadgets(root)
	gadgetFrame = frame
	gadgetSlots = slots
	combo = PursuitViews.combo(root)
	reward = PursuitViews.rewardCard(root)
end

function PursuitUiController.Start(_self: any)
	for index, slot in gadgetSlots do
		slot.button.Activated:Connect(function()
			PursuitController.useGadget(index)
		end)
	end
	local prompt = secure :: PursuitViews.Secure
	prompt.primary.Activated:Connect(function()
		AudioController.playUi("confirm")
		PursuitController.secure()
	end)
	prompt.secondary.Activated:Connect(function()
		AudioController.playUi("confirm")
		PursuitController.warn()
	end)
	local card = reward :: PursuitViews.RewardCard
	card.close.Activated:Connect(function()
		AudioController.playUi("click")
		hideReward()
	end)
	PursuitController.Changed:Connect(PursuitUiController.refresh)
	PursuitController.Toast:Connect(onToast)
	PursuitController.Ended:Connect(PursuitUiController.showReward)
	RunService.PreRender:Connect(PursuitUiController.step)
end

return PursuitUiController
