--!strict
--[[
	Storm — lightning and thunder while it rains hard. Strikes come from the
	server clock (`strike` is pure), so everybody in a server sees the same
	flash. The flash lifts the exposure for a moment; "Reduced flashing" makes
	it one faint swell. Thunder follows by the strike's distance.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)

local AudioController = require(script.Parent.Parent.AudioController)
local ProfileController = require(script.Parent.Parent.ProfileController)

local Storm = {}

Storm.EVERY = 14 -- seconds: at most one strike in each stretch
Storm.CHANCE = 0.6
Storm.MIN_RAIN = 0.6
Storm.LENGTH = 0.45 -- seconds a flash lasts
Storm.EXPOSURE = 1.1 -- stops added by a strike overhead
Storm.REDUCED = 0.15
Storm.DELAY = { 0.4, 5 } -- seconds to the thunder: overhead, far away

export type Strike = { at: number, near: number } -- server time, 0 far .. 1 overhead

-- The strike in the stretch of time around `now`, nil when there is none. Pure.
function Storm.strike(now: number): Strike?
	local index = math.floor(now / Storm.EVERY)
	local function roll(salt: number): number
		return Environment.hash01(Vector3.new(index % 100000, 0, index // 100000), salt)
	end
	if roll(31) > Storm.CHANCE then
		return nil
	end
	return { at = (index + 0.1 + 0.4 * roll(32)) * Storm.EVERY, near = roll(33) }
end

-- Exposure added `since` seconds after a strike: two quick pulses. Pure.
function Storm.flash(since: number, near: number, reduced: boolean): number
	if since < 0 or since > Storm.LENGTH then
		return 0
	end
	local strength = 0.35 + 0.65 * near
	if reduced then
		return Storm.REDUCED * strength * math.sin(math.pi * since / Storm.LENGTH)
	end
	local first = math.max(0, 1 - since / 0.12)
	local second = if since > 0.16 then math.max(0, 1 - (since - 0.16) / 0.28) * 0.75 else 0
	return Storm.EXPOSURE * strength * math.max(first, second)
end

local heard = 0 -- time of the last strike whose thunder was played
local lit = false

-- Per frame: `base` is the exposure without a flash, `covered` in a tunnel.
function Storm.update(now: number, rain: number, base: number, covered: boolean)
	local strike = if rain >= Storm.MIN_RAIN then Storm.strike(now) else nil
	local added = 0
	if strike then
		local since = now - strike.at
		if not covered then
			added = Storm.flash(since, strike.near, ProfileController.getSetting("reducedFlashing") == true)
		end
		local delay = Storm.DELAY[2] + (Storm.DELAY[1] - Storm.DELAY[2]) * strike.near
		if since >= delay and since < delay + 1 and heard ~= strike.at then
			heard = strike.at
			local sound = if strike.near > 0.55 then "thunder_near" else "thunder_far"
			AudioController.playOneShot(sound, "ambient", (0.45 + 0.55 * strike.near) * (if covered then 0.4 else 1))
		end
	end
	if added > 0 or lit then
		Lighting.ExposureCompensation = base + added
		lit = added > 0
	end
end

return Storm
