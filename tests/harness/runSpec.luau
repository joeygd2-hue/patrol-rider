--[[
	Runs one spec file in this process and exits non-zero on failure.

		lune run tests/harness/runSpec.luau tests/specs/core/Rng.spec.luau

	A spec file returns a function(t). See tests/README.md.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local luneTask = require("@lune/task")

local Env = require("./Env")

-- Optional shim extensions (service mocks, area-specific engine shims).
-- tests/harness/Services.luau and every file in tests/harness/ext/ may
-- return { install = function(Env) ... end } and call Env.extend inside.
if fs.isFile("tests/harness/Services.luau") then
	local Services = require("./Services")
	Services.install(Env)
end
if fs.isDir("tests/harness/ext") then
	local names = fs.readDir("tests/harness/ext")
	table.sort(names)
	for _, name in names do
		if string.sub(name, -5) == ".luau" then
			local extension = (require)("./ext/" .. string.sub(name, 1, -6))
			extension.install(Env)
		end
	end
end

local specPath = process.args[1]
if not specPath then
	print("usage: lune run tests/harness/runSpec.luau <spec file>")
	process.exit(2)
end

local MAX_PUMP_STEPS = 3600 -- virtual 60 s at 60 Hz before a yielded test is a timeout

--------------------------------------------------------------------------
-- Assertions
--------------------------------------------------------------------------

local function describeValue(value: any): string
	local kind = typeof(value)
	if kind == "string" then
		return string.format("%q", value)
	elseif kind == "table" then
		local parts = {}
		local count = 0
		for key, item in value do
			count += 1
			if count > 12 then
				table.insert(parts, "...")
				break
			end
			table.insert(parts, tostring(key) .. " = " .. (if type(item) == "table" then "{...}" else tostring(item)))
		end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any, depth: number?): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local level = depth or 0
	if level > 20 then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key], level + 1) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local ASSERT_PREFIX = "ASSERTION FAILED: "

local function fail(message: string)
	error(ASSERT_PREFIX .. message, 0)
end

local function expect(actual: any): any
	local function build(negate: boolean): any
		local matchers = {}
		local function check(pass: boolean, description: string)
			if pass == negate then
				fail("expected " .. describeValue(actual) .. (if negate then " not " else " ") .. description)
			end
		end
		function matchers.toBe(expected: any)
			check(actual == expected, "to be " .. describeValue(expected))
		end
		function matchers.toEqual(expected: any)
			check(deepEqual(actual, expected), "to deep-equal " .. describeValue(expected))
		end
		function matchers.toBeNear(expected: number, epsilon: number?)
			local eps = epsilon or 1e-6
			check(
				type(actual) == "number" and math.abs(actual - expected) <= eps,
				"to be within " .. tostring(eps) .. " of " .. tostring(expected)
			)
		end
		function matchers.toBeTruthy()
			check(actual ~= nil and actual ~= false, "to be truthy")
		end
		function matchers.toBeFalsy()
			check(actual == nil or actual == false, "to be falsy")
		end
		function matchers.toBeNil()
			check(actual == nil, "to be nil")
		end
		function matchers.toBeGreaterThan(expected: number)
			check(actual > expected, "to be > " .. tostring(expected))
		end
		function matchers.toBeGreaterOrEqual(expected: number)
			check(actual >= expected, "to be >= " .. tostring(expected))
		end
		function matchers.toBeLessThan(expected: number)
			check(actual < expected, "to be < " .. tostring(expected))
		end
		function matchers.toBeLessOrEqual(expected: number)
			check(actual <= expected, "to be <= " .. tostring(expected))
		end
		function matchers.toBeBetween(low: number, high: number)
			check(actual >= low and actual <= high, "to be between " .. tostring(low) .. " and " .. tostring(high))
		end
		function matchers.toBeFinite()
			check(
				type(actual) == "number" and actual == actual and math.abs(actual) ~= math.huge,
				"to be a finite number"
			)
		end
		function matchers.toBeType(expected: string)
			check(typeof(actual) == expected or type(actual) == expected, "to have type " .. expected)
		end
		function matchers.toContain(expected: any)
			local found = false
			if type(actual) == "string" then
				found = string.find(actual, expected, 1, true) ~= nil
			elseif type(actual) == "table" then
				for _, item in actual do
					if deepEqual(item, expected) then
						found = true
						break
					end
				end
			end
			check(found, "to contain " .. describeValue(expected))
		end
		function matchers.toHaveLength(expected: number)
			check(#actual == expected, "to have length " .. tostring(expected) .. " (was " .. tostring(#actual) .. ")")
		end
		function matchers.toThrow(pattern: string?)
			local ok, err = pcall(actual)
			local matched = not ok
			if matched and pattern then
				matched = string.find(tostring(err), pattern, 1, true) ~= nil
			end
			if matched == negate then
				fail(
					"expected function"
						.. (if negate then " not" else "")
						.. " to throw"
						.. (if pattern then " matching " .. pattern else "")
						.. (if ok then " (it did not throw)" else " (threw: " .. tostring(err) .. ")")
				)
			end
		end
		return matchers
	end
	local matchers = build(false)
	matchers.never = build(true)
	return matchers
end

--------------------------------------------------------------------------
-- Collect
--------------------------------------------------------------------------

type Test = { name: string, fn: () -> (), skip: boolean }

local tests: { Test } = {}
local scopeStack: { string } = {}
local beforeEachStack: { { () -> () } } = { {} }
local afterEachStack: { { () -> () } } = { {} }
local hooksFor: { [Test]: { before: { () -> () }, after: { () -> () } } } = {}

local currentEnv: any = nil
local expectingErrors = false

local t = {}
t.expect = expect

function t.describe(name: string, body: () -> ())
	table.insert(scopeStack, name)
	table.insert(beforeEachStack, {})
	table.insert(afterEachStack, {})
	body()
	table.remove(afterEachStack)
	table.remove(beforeEachStack)
	table.remove(scopeStack)
end

local function addTest(name: string, fn: () -> (), skip: boolean)
	local fullName = table.concat(scopeStack, " > ")
	fullName = if fullName == "" then name else fullName .. " > " .. name
	local test = { name = fullName, fn = fn, skip = skip }
	local before, after = {}, {}
	for _, hooks in beforeEachStack do
		for _, hook in hooks do
			table.insert(before, hook)
		end
	end
	for index = #afterEachStack, 1, -1 do
		for _, hook in afterEachStack[index] do
			table.insert(after, hook)
		end
	end
	hooksFor[test] = { before = before, after = after }
	table.insert(tests, test)
end

function t.it(name: string, fn: () -> ())
	addTest(name, fn, false)
end

function t.skip(name: string, fn: (() -> ())?)
	addTest(name, fn or function() end, true)
end

function t.beforeEach(fn: () -> ())
	table.insert(beforeEachStack[#beforeEachStack], fn)
end

function t.afterEach(fn: () -> ())
	table.insert(afterEachStack[#afterEachStack], fn)
end

-- Fresh environment (new DataModel, empty module cache, clock at 0).
function t.newEnv(options: any): any
	currentEnv = Env.new(options)
	return currentEnv
end

-- Loads a Lune helper module from the tests directory, e.g.
-- t.load("sim/VehicleRig") -> tests/sim/VehicleRig.luau. Helpers are plain
-- Lune modules (they may require "@lune/roblox"). Prefer calling this at the
-- top of the spec function rather than inside a test body.
function t.load(name: string): any
	return (require)("../" .. name)
end

-- Call inside a test that intentionally triggers errors in spawned threads.
function t.expectErrors()
	expectingErrors = true
end

--------------------------------------------------------------------------
-- Run
--------------------------------------------------------------------------

local chunk = luau.load(fs.readFile(specPath), { debugName = specPath })
local spec = chunk()
if type(spec) ~= "function" then
	print("FAIL " .. specPath .. ": spec file must return function(t)")
	process.exit(1)
end

local okCollect, collectErr = pcall(spec, t)
if not okCollect then
	print("FAIL " .. specPath .. ": error while collecting tests: " .. tostring(collectErr))
	process.exit(1)
end

local passed, failed, skipped = 0, 0, 0
local failures: { string } = {}

local function formatError(err: any): (string, boolean)
	local text = tostring(err)
	local start = string.find(text, ASSERT_PREFIX, 1, true)
	if start then
		return string.sub(text, start + #ASSERT_PREFIX), true
	end
	return text, false
end

local function describeFailure(err: any, trace: string): string
	local text, isAssertion = formatError(err)
	if isAssertion then
		-- An assertion message is self-explanatory; other errors get the trace.
		local _, line = string.match(trace, '%[string "([^"]+%.spec%.luau)"%]:(%d+)')
		return text .. (if line then " (spec line " .. line .. ")" else "")
	end
	return text .. "\n" .. trace
end

local function runBody(fn: () -> ()): (boolean, string?)
	-- The body runs under xpcall so an error raised after a yield (real IO,
	-- the virtual clock) fails the test: once Lune's scheduler resumes the
	-- thread, a bare error would only be printed and the test would pass.
	local failure: any = nil
	local failureTrace = ""
	local thread = coroutine.create(function()
		local okBody, errBody = xpcall(fn, function(message: any): any
			failureTrace = debug.traceback()
			return message
		end)
		if not okBody then
			failure = errBody
		end
	end)
	local ok, err = coroutine.resume(thread)
	if not ok then
		return false, describeFailure(err, debug.traceback(thread))
	end
	local steps = 0
	while coroutine.status(thread) == "suspended" do
		-- The body may be waiting on real Lune IO (a helper being required) or
		-- on the virtual clock. Let Lune's scheduler run first, then advance
		-- virtual time.
		luneTask.wait()
		if coroutine.status(thread) ~= "suspended" then
			break
		end
		steps += 1
		if steps > MAX_PUMP_STEPS then
			return false, "test still yielded after " .. tostring(MAX_PUMP_STEPS / 60) .. " virtual seconds"
		end
		if currentEnv then
			currentEnv.advance(1 / 60)
		end
	end
	if failure ~= nil then
		return false, describeFailure(failure, failureTrace)
	end
	return true, nil
end

for _, test in tests do
	if test.skip then
		skipped += 1
		continue
	end
	expectingErrors = false
	local hooks = hooksFor[test]
	local ok, message = true, nil :: string?
	for _, hook in hooks.before do
		ok, message = runBody(hook)
		if not ok then
			break
		end
	end
	if ok then
		ok, message = runBody(test.fn)
	end
	for _, hook in hooks.after do
		local hookOk, hookMessage = runBody(hook)
		if ok and not hookOk then
			ok, message = false, hookMessage
		end
	end
	if ok and currentEnv and not expectingErrors then
		local errors = currentEnv.errors()
		if #errors > 0 then
			ok = false
			message = "unhandled error in spawned thread: " .. errors[1].message .. "\n" .. errors[1].trace
		end
	end
	if currentEnv then
		currentEnv.clearErrors()
	end
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, "  ✗ " .. test.name .. "\n      " .. string.gsub(message or "?", "\n", "\n      "))
	end
end

local status = if failed == 0 then "PASS" else "FAIL"
print(string.format("%s %s  (%d passed, %d failed, %d skipped)", status, specPath, passed, failed, skipped))
for _, line in failures do
	print(line)
end
process.exit(if failed == 0 then 0 else 1)
