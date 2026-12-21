--!strict
--[[
	Motion — every UI transition goes through here so that one switch
	(GuiService.ReducedMotionEnabled) turns them all into instant changes.

		Motion.tween(frame, { BackgroundTransparency = 0 })            -- 0.18 s Quad Out
		Motion.tween(frame, { Position = p }, Theme.Motion.Out)
		Motion.pulse(label, "TextTransparency", 0.4, 0.5)               -- looping, cancelled on reduced motion

	Tweens are client-side and cosmetic; game state never waits on them.
]]

local TweenService = game:GetService("TweenService")

local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

local Motion = {}

-- Forces instant transitions (tests, low graphics). nil = follow the OS setting.
local override: boolean? = nil

-- True when transitions should be skipped.
function Motion.reduced(): boolean
	if override ~= nil then
		return override
	end
	return Layout.reducedMotion()
end

-- Overrides the reduced-motion switch (nil restores the OS setting).
function Motion.setReduced(value: boolean?)
	override = value
end

-- Tweens `goals` over `duration` seconds (default Theme.Motion.In), or sets
-- them at once when motion is reduced. Returns the Tween, or nil.
function Motion.tween(instance: Instance, goals: { [string]: any }, duration: number?, style: Enum.EasingStyle?): Tween?
	local time = duration or Theme.Motion.In
	if Motion.reduced() or time <= 0 then
		local target: any = instance
		for property, value in goals do
			target[property] = value
		end
		return nil
	end
	local info = TweenInfo.new(time, style or Theme.Motion.Style, Enum.EasingDirection.Out)
	local tween = TweenService:Create(instance, info, goals)
	tween:Play()
	return tween
end

-- A gentle looping pulse of one numeric property between its current value
-- and `to`. Skipped (value left unchanged) when motion is reduced. Returns a
-- stop function that restores the starting value.
function Motion.pulse(instance: Instance, property: string, to: number, period: number): () -> ()
	local from = (instance :: any)[property]
	if Motion.reduced() then
		return function() end
	end
	local info = TweenInfo.new(period * 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	local tween = TweenService:Create(instance, info, { [property] = to })
	tween:Play()
	local target: any = instance
	return function()
		tween:Cancel()
		target[property] = from
	end
end

return Motion
