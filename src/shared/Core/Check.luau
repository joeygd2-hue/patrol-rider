--!strict
--[[
	Check — runtime validators for untrusted values (everything a client
	sends). A validator is a function (value) -> boolean and never throws.

		local validPaint = Check.shape({
			slot = Check.oneOf({ "Body", "Rims" }),
			color = Check.integerRange(1, 64),
		})
		if not validPaint(payload) then return end

	Rules of thumb: numbers must be finite, strings and tables are length
	bounded, shapes reject unknown keys.
]]

local Check = {}

export type Validator = (value: any) -> boolean

local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

Check.isFinite = isFinite

function Check.any(): Validator
	return function(_value: any): boolean
		return true
	end
end

function Check.boolean(): Validator
	return function(value: any): boolean
		return type(value) == "boolean"
	end
end

function Check.number(): Validator
	return function(value: any): boolean
		return type(value) == "number" and isFinite(value)
	end
end

function Check.numberRange(min: number, max: number): Validator
	return function(value: any): boolean
		return type(value) == "number" and isFinite(value) and value >= min and value <= max
	end
end

function Check.integer(): Validator
	return function(value: any): boolean
		return type(value) == "number" and isFinite(value) and value % 1 == 0
	end
end

function Check.integerRange(min: number, max: number): Validator
	return function(value: any): boolean
		return type(value) == "number" and isFinite(value) and value % 1 == 0 and value >= min and value <= max
	end
end

function Check.string(maxLength: number?): Validator
	local limit = maxLength or 64
	return function(value: any): boolean
		return type(value) == "string" and #value <= limit
	end
end

-- Identifier-like string: letters, digits, underscore, dash, dot.
function Check.id(maxLength: number?): Validator
	local limit = maxLength or 48
	return function(value: any): boolean
		return type(value) == "string"
			and #value > 0
			and #value <= limit
			and string.match(value, "^[%w_%-%.]+$") ~= nil
	end
end

function Check.oneOf(options: { any }): Validator
	local set: { [any]: boolean } = {}
	for _, option in options do
		set[option] = true
	end
	return function(value: any): boolean
		return value ~= nil and set[value] == true
	end
end

function Check.optional(inner: Validator): Validator
	return function(value: any): boolean
		return value == nil or inner(value)
	end
end

function Check.vector3(maxMagnitude: number?): Validator
	local limit = maxMagnitude or 1e6
	return function(value: any): boolean
		if typeof(value) ~= "Vector3" then
			return false
		end
		local x, y, z = value.X, value.Y, value.Z
		if not (isFinite(x) and isFinite(y) and isFinite(z)) then
			return false
		end
		return math.abs(x) <= limit and math.abs(y) <= limit and math.abs(z) <= limit
	end
end

function Check.instance(className: string): Validator
	return function(value: any): boolean
		return typeof(value) == "Instance" and (value :: Instance):IsA(className)
	end
end

function Check.array(inner: Validator, maxLength: number?): Validator
	local limit = maxLength or 64
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		local count = 0
		for key, item in value do
			count += 1
			if count > limit or type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
				return false
			end
			if not inner(item) then
				return false
			end
		end
		return count == #value
	end
end

function Check.map(keyValidator: Validator, valueValidator: Validator, maxEntries: number?): Validator
	local limit = maxEntries or 64
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		local count = 0
		for key, item in value do
			count += 1
			if count > limit or not keyValidator(key) or not valueValidator(item) then
				return false
			end
		end
		return true
	end
end

-- Table with exactly the listed keys (optional ones may be absent); any
-- unknown key fails validation.
function Check.shape(fields: { [string]: Validator }): Validator
	return function(value: any): boolean
		if type(value) ~= "table" then
			return false
		end
		for key in value do
			if type(key) ~= "string" or fields[key] == nil then
				return false
			end
		end
		for key, validator in fields do
			if not validator(value[key]) then
				return false
			end
		end
		return true
	end
end

-- Validates a remote's positional arguments. Extra arguments are rejected.
function Check.args(validators: { Validator }, ...: any): boolean
	local count = select("#", ...)
	if count > #validators then
		return false
	end
	for index, validator in validators do
		local value = if index <= count then (select(index, ...)) else nil
		if not validator(value) then
			return false
		end
	end
	return true
end

return Check
