--[[
	Test runner: executes every *.spec.luau under tests/specs, each in its own
	Lune process (so a crash or hang in one spec cannot affect the others).

		lune run tests/run.luau              -- all specs
		lune run tests/run.luau vehicle      -- only paths containing "vehicle"

	Requires build/test.rbxl (tools/test.sh builds it first).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local filter = process.args[1]

local function collect(dir: string, into: { string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			collect(path, into)
		elseif string.sub(name, -10) == ".spec.luau" then
			table.insert(into, path)
		end
	end
end

local placePath = process.env.PR_PLACE or "build/test.rbxl"
if not fs.isFile(placePath) then
	print("build/test.rbxl is missing — run tools/test.sh (it builds the place first)")
	process.exit(2)
end

local specs: { string } = {}
if fs.isDir("tests/specs") then
	collect("tests/specs", specs)
end
table.sort(specs)

local ran, failedSpecs = 0, {}
local totalPassed, totalFailed, totalSkipped = 0, 0, 0

for _, spec in specs do
	if filter and not string.find(spec, filter, 1, true) then
		continue
	end
	ran += 1
	local result = process.exec("lune", { "run", "tests/harness/runSpec.luau", spec }, { stdio = "default" })
	local output = (result.stdout or "") .. (result.stderr or "")
	output = string.gsub(output, "%s+$", "")
	print(output)
	local passed, failed, skipped = string.match(output, "%((%d+) passed, (%d+) failed, (%d+) skipped%)")
	if passed then
		totalPassed += tonumber(passed) :: number
		totalFailed += tonumber(failed) :: number
		totalSkipped += tonumber(skipped) :: number
	end
	if result.code ~= 0 then
		table.insert(failedSpecs, spec)
		if not passed then
			totalFailed += 1
		end
	end
end

print(string.rep("-", 72))
print(
	string.format(
		"%d spec files, %d tests passed, %d failed, %d skipped",
		ran,
		totalPassed,
		totalFailed,
		totalSkipped
	)
)
if #failedSpecs > 0 then
	print("FAILED: " .. table.concat(failedSpecs, ", "))
	process.exit(1)
end
process.exit(0)
