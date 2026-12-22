--!strict
--[[
	AnalyticsService — the one place that talks to Roblox's AnalyticsService.

	Wraps the documented Log* calls (research/05 §8) so the rest of the game
	cannot get an argument wrong (transactionType is the enum item NAME,
	custom-field values are strings, amounts are positive, steps 1..100) and
	cannot blow the platform limits:

	  * request budget: the documented global limit is 120 + 20 × CCU requests
	    per minute for the whole experience. This server spends at most
	    BASE_PER_MINUTE + PER_PLAYER_PER_MINUTE × its own players per rolling
	    minute (well under its share) and drops the rest, counting what it
	    dropped;
	  * at most MAX_CUSTOM_NAMES distinct custom event names (the platform
	    groups everything past 100 as "Other");
	  * funnel steps are logged once per funnel session (a repeat is ignored by
	    the platform anyway; skipping it saves budget).

	Events are only sent from live servers. In Studio they are recorded in a
	small local ring buffer (`recent()`) and dropped, because "events can't be
	sent from the client or Studio"; set `sendInStudio = true` to exercise the
	real calls (the offline tests do).

	Funnels
	  "Onboarding"       LogOnboardingFunnelStepEvent (one per player, ever)
	  anything else      LogFunnelStepEvent; a step-1 call starts a new funnel
	                     session (recurring funnels such as one per pursuit)
]]

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)

local log = Log.scope("Analytics")

local Service = {
	-- Send real events while running in Studio (default false: Studio cannot
	-- send them). Tests switch it on.
	sendInStudio = false,
}

local BASE_PER_MINUTE = 60
local PER_PLAYER_PER_MINUTE = 10
local MAX_CUSTOM_NAMES = 90
local MAX_FIELDS = 3
local RECENT_SIZE = 200
local FIELD_KEYS = { "CustomField01", "CustomField02", "CustomField03" }

export type Record = { method: string, player: number, name: string, value: number?, time: number }

local window: { number } = {} -- os.clock() of each request sent in the last minute
local customNames: { [string]: boolean } = {}
local customNameCount = 0
local funnelSessions: { [Player]: { [string]: { id: string, steps: { [number]: boolean } } } } = {}
local onboardingSteps: { [Player]: { [number]: boolean } } = {}
local recentRecords: { Record } = {}
local dropped = 0

local function remember(method: string, player: Player, name: string, value: number?)
	table.insert(
		recentRecords,
		{ method = method, player = player.UserId, name = name, value = value, time = os.clock() }
	)
	if #recentRecords > RECENT_SIZE then
		table.remove(recentRecords, 1)
	end
end

local function live(): boolean
	return Service.sendInStudio or not RunService:IsStudio()
end

-- Takes one request from the rolling-minute budget. False when it is spent.
local function takeBudget(): boolean
	local now = os.clock()
	while window[1] and now - window[1] >= 60 do
		table.remove(window, 1)
	end
	local limit = BASE_PER_MINUTE + PER_PLAYER_PER_MINUTE * #Players:GetPlayers()
	if #window >= limit then
		dropped += 1
		return false
	end
	table.insert(window, now)
	return true
end

-- Converts { key = value } into the platform's custom-field dictionary:
-- up to three entries, sorted by key, each value "key: value" (strings only).
local function customFields(fields: { [string]: string }?): { [string]: string }?
	if not fields then
		return nil
	end
	local keys: { string } = {}
	for key in fields do
		table.insert(keys, key)
	end
	if #keys == 0 then
		return nil
	end
	table.sort(keys)
	local out: { [string]: string } = {}
	for index = 1, math.min(MAX_FIELDS, #keys) do
		local key = keys[index]
		local fieldKey = FIELD_KEYS[index]
		if string.match(key, "^CustomField0%d$") then
			fieldKey = key
			out[fieldKey] = tostring(fields[key])
		else
			out[fieldKey] = key .. ": " .. tostring(fields[key])
		end
	end
	return out
end

-- Runs one Log* call through the budget, never throwing.
local function send(method: string, player: Player, name: string, value: number?, call: () -> ()): boolean
	if player.Parent == nil then
		return false
	end
	remember(method, player, name, value)
	if not live() or not takeBudget() then
		return false
	end
	local ok, err = pcall(call)
	if not ok then
		log.warn("%s(%s) failed: %s", method, name, tostring(err))
	end
	return ok
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- Logs one funnel step (1..100). "Onboarding" uses the onboarding funnel;
-- other names are recurring funnels whose step 1 opens a new session. A
-- repeated step in the same session is skipped. Does not yield.
function Service.funnel(player: Player, funnelName: string, step: number, stepName: string)
	if type(step) ~= "number" or step ~= step or step < 1 or step > 100 then
		return
	end
	local index = math.floor(step)
	if funnelName == "Onboarding" then
		local seen = onboardingSteps[player]
		if not seen then
			seen = {}
			onboardingSteps[player] = seen
		end
		if seen[index] then
			return
		end
		seen[index] = true
		send("LogOnboardingFunnelStepEvent", player, stepName, index, function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, index, stepName)
		end)
		return
	end
	local byName = funnelSessions[player]
	if not byName then
		byName = {}
		funnelSessions[player] = byName
	end
	local session = byName[funnelName]
	if index == 1 or not session then
		session = { id = HttpService:GenerateGUID(false), steps = {} }
		byName[funnelName] = session
	end
	local current = session :: { id: string, steps: { [number]: boolean } }
	if current.steps[index] then
		return
	end
	current.steps[index] = true
	send("LogFunnelStepEvent", player, funnelName, index, function()
		AnalyticsService:LogFunnelStepEvent(player, funnelName, current.id, index, stepName)
	end)
end

-- Logs a custom event with an optional value (default 1) and up to three
-- fields ({ outcome = "caught" } becomes CustomField01 = "outcome: caught").
-- Event names past the 90th distinct one are dropped. Does not yield.
function Service.custom(player: Player, eventName: string, value: number?, fields: { [string]: string }?)
	if type(eventName) ~= "string" or eventName == "" then
		return
	end
	if not customNames[eventName] then
		if customNameCount >= MAX_CUSTOM_NAMES then
			dropped += 1
			return
		end
		customNames[eventName] = true
		customNameCount += 1
	end
	local amount = if type(value) == "number" and value == value and math.abs(value) ~= math.huge then value else 1
	local extra = customFields(fields)
	send("LogCustomEvent", player, eventName, amount, function()
		AnalyticsService:LogCustomEvent(player, eventName, amount, extra)
	end)
end

-- Logs a currency movement. `flow` is "Source" or "Sink", `amount` > 0,
-- `balance` the balance after it, `transactionType` an
-- Enum.AnalyticsEconomyTransactionType item name ("Gameplay", "Shop", ...).
function Service.economy(
	player: Player,
	flow: "Source" | "Sink",
	currency: string,
	amount: number,
	balance: number,
	transactionType: string,
	sku: string?
)
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 or amount == math.huge then
		return
	end
	local flowType = if flow == "Sink" then Enum.AnalyticsEconomyFlowType.Sink else Enum.AnalyticsEconomyFlowType.Source
	local ending = math.max(0, if balance == balance then balance else 0)
	send("LogEconomyEvent", player, currency, amount, function()
		AnalyticsService:LogEconomyEvent(player, flowType, currency, amount, ending, transactionType, sku or "")
	end)
end

-- Logs a progression step, e.g. ("Rank", "Complete", 5, "Corporal").
function Service.progression(
	player: Player,
	path: string,
	status: "Start" | "Complete" | "Fail" | "Custom",
	level: number,
	levelName: string?
)
	local statusEnum = Enum.AnalyticsProgressionType.Custom
	if status == "Start" then
		statusEnum = Enum.AnalyticsProgressionType.Start
	elseif status == "Complete" then
		statusEnum = Enum.AnalyticsProgressionType.Complete
	elseif status == "Fail" then
		statusEnum = Enum.AnalyticsProgressionType.Fail
	end
	send("LogProgressionEvent", player, path, level, function()
		AnalyticsService:LogProgressionEvent(player, path, statusEnum, level, levelName or "")
	end)
end

-- Requests dropped by the budget or the event-name cap since boot.
function Service.droppedCount(): number
	return dropped
end

-- The last few calls made through this service (including those not sent),
-- newest last. For debugging and tests.
function Service.recent(): { Record }
	return table.clone(recentRecords)
end

function Service.Init(_self: any)
	Players.PlayerRemoving:Connect(function(player: Player)
		funnelSessions[player] = nil
		onboardingSteps[player] = nil
	end)
end

return Service
