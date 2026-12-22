--!strict
--[[
	NotificationController — Notify toasts and the big banners.

		toasts   Types.Toast of kind info / success / warning / error / reward:
		         compact cards (accent strip per kind, kind tag, title, body),
		         stacked centre-low above the bottom HUD row, newest at the
		         bottom, at most MAX_TOASTS visible, auto-dismissed after
		         `duration` (default 3.5 s); identical toasts within a second
		         merge instead of stacking
		banners  kind "rank" and "achievement": a gold banner top centre with
		         the title and body (PROMOTED / COMMENDATION), queued so two
		         never overlap

	Frames are pooled: nothing is created after Init. Other controllers can
	raise local toasts with NotificationController.toast(toast).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Types = require(Shared.Types)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)

local NotificationController = { Priority = 80 }

NotificationController.MAX_TOASTS = 3
NotificationController.DEFAULT_DURATION = 3.5
NotificationController.BANNER_DURATION = 4.5
NotificationController.WIDTH = 420

local Color = Theme.Color
local make = Components.make

type ToastView = {
	frame: Frame,
	strip: Frame,
	tag: TextLabel,
	title: TextLabel,
	body: TextLabel,
	expires: number,
	key: string,
	order: number,
}

type BannerView = { frame: Frame, tag: TextLabel, title: TextLabel, body: TextLabel }

local KIND_TAG: { [string]: string } = {
	info = "INFO",
	success = "DONE",
	warning = "WARNING",
	error = "ERROR",
	reward = "REWARD",
	rank = "PROMOTED",
	achievement = "COMMENDATION",
}

local KIND_SOUND: { [string]: string } = {
	info = "toast",
	success = "confirm",
	warning = "warning",
	error = "error",
	reward = "reward",
	rank = "rank",
	achievement = "achievement",
}

local pool: { ToastView } = {}
local banner: BannerView? = nil
local bannerQueue: { Types.Toast } = {}
local bannerUntil = 0
local orderCounter = 0
local stats = { toasts = 0, banners = 0, merged = 0 }

local function buildToast(parent: Instance, index: number): ToastView
	local frame = Components.panel({
		Name = "Toast" .. index,
		Size = UDim2.fromOffset(NotificationController.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		hud = true,
		Visible = false,
		Parent = parent,
	})
	local strip = make("Frame", {
		Name = "Strip",
		BackgroundColor3 = Color.Accent,
		BorderSizePixel = 0,
		Size = UDim2.new(0, 4, 1, 0),
		Parent = frame,
	})
	Components.corner(strip, 2)
	local content = make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -28, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = frame,
	})
	Components.padding(content, 0, Theme.Space.s)
	Components.list(content, { Padding = UDim.new(0, 2) })
	local tag = Components.label({
		Name = "Tag",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = 13,
		TextColor3 = Theme.readable(Color.Accent),
		Size = UDim2.new(1, 0, 0, 15),
		LayoutOrder = 1,
		Parent = content,
	})
	local title = Components.label({
		Name = "Title",
		Text = "",
		FontFace = Theme.Font.BodyBold,
		TextSize = Theme.TextSize.Body,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		Parent = content,
	})
	local body = Components.label({
		Name = "Body",
		Text = "",
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 3,
		Parent = content,
	})
	return { frame = frame, strip = strip, tag = tag, title = title, body = body, expires = 0, key = "", order = 0 }
end

local function buildBanner(parent: Instance): BannerView
	local frame = Components.panel({
		Name = "Banner",
		hud = true,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 20),
		Size = UDim2.fromOffset(560, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = parent,
	})
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color.Gold
	stroke.Transparency = 0.2
	stroke.Thickness = 2
	Components.padding(frame, Theme.Space.xl, Theme.Space.m)
	Components.list(frame, { Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Center })
	local tag = Components.label({
		Name = "Tag",
		Text = "",
		FontFace = Theme.Font.BodyHeavy,
		TextSize = Theme.TextSize.Small,
		TextColor3 = Color.Gold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 0, 16),
		LayoutOrder = 1,
		Parent = frame,
	})
	local title = Components.label({
		Name = "Title",
		Text = "",
		FontFace = Theme.Font.DisplayHeavy,
		TextSize = Theme.TextSize.Title,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 2,
		Parent = frame,
	})
	local body = Components.label({
		Name = "Body",
		Text = "",
		TextSize = Theme.TextSize.Label,
		TextColor3 = Color.TextDim,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = 3,
		Parent = frame,
	})
	return { frame = frame, tag = tag, title = title, body = body }
end

local function showBanner(toast: Types.Toast)
	local view = banner
	if not view then
		return
	end
	view.tag.Text = KIND_TAG[toast.kind] or string.upper(toast.kind)
	view.title.Text = string.upper(toast.title)
	view.body.Text = toast.body or ""
	view.body.Visible = (toast.body or "") ~= ""
	view.frame.Visible = true
	view.frame.Position = UDim2.new(0.5, 0, 0, -40)
	Motion.tween(view.frame, { Position = UDim2.new(0.5, 0, 0, 20) }, Theme.Motion.Slow)
	bannerUntil = os.clock() + math.max(toast.duration or NotificationController.BANNER_DURATION, 2)
	stats.banners += 1
	AudioController.playUi(KIND_SOUND[toast.kind] or "toast")
end

local function visibleToasts(): { ToastView }
	local list: { ToastView } = {}
	for _, view in pool do
		if view.frame.Visible then
			table.insert(list, view)
		end
	end
	table.sort(list, function(a: ToastView, b: ToastView): boolean
		return a.order < b.order
	end)
	return list
end

-- Shows a toast (or a banner for kind "rank" / "achievement"). Does not yield.
function NotificationController.toast(toast: Types.Toast)
	if type(toast) ~= "table" or type(toast.title) ~= "string" then
		return
	end
	if toast.kind == "rank" or toast.kind == "achievement" then
		table.insert(bannerQueue, toast)
		return
	end
	local now = os.clock()
	local key = toast.slot or (toast.kind .. "|" .. toast.title .. "|" .. (toast.body or ""))
	for _, view in pool do
		if view.frame.Visible and view.key == key then
			-- the same toast again: extend it rather than stacking a copy
			view.title.Text = toast.title
			view.body.Text = toast.body or ""
			view.expires = now + (toast.duration or NotificationController.DEFAULT_DURATION)
			stats.merged += 1
			return
		end
	end
	local shown = visibleToasts()
	local view: ToastView? = nil
	if #shown >= NotificationController.MAX_TOASTS then
		view = shown[1] -- recycle the oldest
	else
		for _, candidate in pool do
			if not candidate.frame.Visible then
				view = candidate
				break
			end
		end
	end
	if not view then
		return -- before Start
	end
	local target: ToastView = view
	local color = Theme.kindColor(toast.kind)
	orderCounter += 1
	target.order = orderCounter
	target.key = key
	target.frame.LayoutOrder = orderCounter
	target.strip.BackgroundColor3 = color
	target.tag.Text = KIND_TAG[toast.kind] or string.upper(toast.kind)
	target.tag.TextColor3 = Theme.readable(color)
	target.title.Text = toast.title
	target.body.Text = toast.body or ""
	target.body.Visible = (toast.body or "") ~= ""
	target.expires = now + (toast.duration or NotificationController.DEFAULT_DURATION)
	target.frame.Visible = true
	target.frame.BackgroundTransparency = 1
	Motion.tween(
		target.frame,
		{ BackgroundTransparency = Theme.Transparency.Hud },
		Theme.Motion.Toast,
		Theme.Motion.ToastStyle
	)
	stats.toasts += 1
	AudioController.playUi(KIND_SOUND[toast.kind] or "toast")
end

-- Counters: toasts, banners, merged.
function NotificationController.stats(): { [string]: number }
	return table.clone(stats)
end

-- Expires toasts and advances the banner queue. Does not yield.
function NotificationController.step(_dt: number)
	local now = os.clock()
	for _, view in pool do
		if view.frame.Visible and now >= view.expires then
			view.frame.Visible = false
			view.key = ""
		end
	end
	local view = banner
	if view then
		if view.frame.Visible and now >= bannerUntil then
			view.frame.Visible = false
		end
		if not view.frame.Visible and #bannerQueue > 0 then
			showBanner(table.remove(bannerQueue, 1) :: Types.Toast)
		end
	end
end

function NotificationController.Init(_self: any)
	local _, root = Components.screen("Notifications", { order = 30 })
	local stack = make("Frame", {
		Name = "Stack",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -250),
		Size = UDim2.fromOffset(NotificationController.WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root,
	})
	Components.list(stack, {
		Padding = UDim.new(0, Theme.Space.s),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
	for index = 1, NotificationController.MAX_TOASTS + 1 do
		pool[index] = buildToast(stack, index)
	end
	banner = buildBanner(root)
	Net.on("Notify", NotificationController.toast)
end

function NotificationController.Start(_self: any)
	RunService.Heartbeat:Connect(NotificationController.step)
end

return NotificationController
