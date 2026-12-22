--!strict
--[[
	SettingsSchema — the single definition of what a valid Types.Settings is.

	Used by SettingsService (the UpdateSettings remote: every key is validated
	and clamped here before it reaches the profile), by ProfileSchema (loaded
	data) and by the client ProfileController (so an optimistic local change is
	normalised exactly the way the server will normalise it).

	kind
	  "enum"     one of `values`
	  "boolean"
	  "number"   finite, clamped to [min, max], rounded to `step`
	  "integer"  finite, rounded, clamped to [min, max]
	  "id"       short identifier (letters, digits, _ - .) chosen from a list
	             another system owns (radar themes, dispatcher voices), so only
	             its shape is checked here
]]

local Types = require(script.Parent.Parent.Types)

export type Spec = {
	kind: "enum" | "boolean" | "number" | "integer" | "id",
	default: any,
	values: { string }?,
	min: number?,
	max: number?,
	step: number?,
	maxLength: number?,
	internal: boolean?, -- set by the game itself: no control in the settings menu
}

local SettingsSchema = {}

local function volume(default: number): Spec
	return { kind = "number", default = default, min = 0, max = 1, step = 0.01 }
end

SettingsSchema.specs = {
	transmission = { kind = "enum", default = "auto", values = { "auto", "manual" } },
	speedUnit = { kind = "enum", default = "mph", values = { "mph", "kph" } },
	cameraMode = {
		kind = "enum",
		default = "near",
		values = { "near", "chase", "cockpit", "hood", "bumper", "wheel", "cinematic" },
	},
	masterVolume = volume(1),
	engineVolume = volume(0.8),
	sirenVolume = volume(0.7),
	radioVolume = volume(0.9),
	ambientVolume = volume(0.6),
	musicVolume = volume(0.8),
	uiVolume = volume(0.8),
	radarTheme = { kind = "id", default = "amber", maxLength = 24 },
	radarAudio = { kind = "boolean", default = true },
	radarThreshold = { kind = "integer", default = 15, min = 1, max = 60 },
	dispatcher = { kind = "id", default = "delta", maxLength = 24 },
	subtitles = { kind = "boolean", default = true },
	reducedFlashing = { kind = "boolean", default = false },
	cameraShake = { kind = "boolean", default = true },
	steeringAssist = { kind = "boolean", default = true },
	tractionControl = { kind = "boolean", default = true }, -- off: wheelspin, and slides hold (ChassisDrift)
	-- World/SkyChoice.ORDER
	sky = { kind = "enum", default = "sunset", values = { "sunset", "sunny", "cloudy", "night", "live" } },
	graphicsLow = { kind = "boolean", default = false },
	graphicsChosen = { kind = "boolean", default = false, internal = true }, -- see ProfileController.getSetting
	-- "clean": one small ring gauge, the rest only while it is needed (HudController)
	hudStyle = { kind = "enum", default = "full", values = { "full", "clean" } },
	hudScale = { kind = "number", default = 1, min = 0.75, max = 1.25, step = 0.05 }, -- UI/Layout.HUD_SCALE_MIN/MAX
} :: { [string]: Spec }

local function isFinite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- Validates one setting. Returns true and the normalised value (numbers are
-- clamped and rounded), or false when the key is unknown or the value cannot
-- be used at all.
function SettingsSchema.validate(key: any, value: any): (boolean, any)
	if type(key) ~= "string" then
		return false, nil
	end
	local spec = SettingsSchema.specs[key]
	if not spec then
		return false, nil
	end
	if spec.kind == "boolean" then
		if type(value) ~= "boolean" then
			return false, nil
		end
		return true, value
	elseif spec.kind == "enum" then
		if type(value) ~= "string" or not table.find(spec.values :: { string }, value) then
			return false, nil
		end
		return true, value
	elseif spec.kind == "id" then
		if
			type(value) ~= "string"
			or #value == 0
			or #value > (spec.maxLength or 24)
			or string.match(value, "^[%w_%-%.]+$") == nil
		then
			return false, nil
		end
		return true, value
	end
	if type(value) ~= "number" or not isFinite(value) then
		return false, nil
	end
	local min, max = spec.min or 0, spec.max or 1
	local number = math.clamp(value, min, max)
	if spec.kind == "integer" then
		number = math.clamp(math.floor(number + 0.5), min, max)
	elseif spec.step then
		-- divide by an integer (1 / step) so 0.7 stays 0.7 instead of 0.7000000000000001
		local perUnit = math.floor(1 / spec.step + 0.5)
		number = math.clamp(math.floor(number * perUnit + 0.5) / perUnit, min, max)
	end
	return true, number
end

-- Default settings. Every call returns a fresh table.
function SettingsSchema.defaults(): Types.Settings
	local settings: { [string]: any } = {}
	for key, spec in SettingsSchema.specs do
		settings[key] = spec.default
	end
	return settings :: any
end

-- A complete, valid settings table from anything: known keys with valid
-- values are kept (normalised), everything else falls back to the default.
function SettingsSchema.sanitize(raw: any): Types.Settings
	local settings: { [string]: any } = SettingsSchema.defaults() :: any
	if type(raw) == "table" then
		for key in SettingsSchema.specs do
			local ok, value = SettingsSchema.validate(key, raw[key])
			if ok then
				settings[key] = value
			end
		end
	end
	return settings :: any
end

-- Applies the valid entries of an untrusted patch to a settings table
-- (mutates it). Returns the keys whose value actually changed.
function SettingsSchema.applyPatch(settings: Types.Settings, patch: any): { string }
	local changed: { string } = {}
	if type(patch) ~= "table" then
		return changed
	end
	local target = settings :: any
	for key, raw in patch do
		local ok, value = SettingsSchema.validate(key, raw)
		if ok and target[key] ~= value then
			target[key] = value
			table.insert(changed, key)
		end
	end
	table.sort(changed)
	return changed
end

return SettingsSchema
