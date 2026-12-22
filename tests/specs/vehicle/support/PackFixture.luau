-- Synthetic mesh packs for the specs: runs demo_pack.py (tools/vehicle/meshpack.py)
-- once per process and turns its Luau output into ModuleScripts. Call `load()` at the
-- top of the spec function (it runs a process and reads files).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local PackFixture = {}

local OUT = "build/fixtures/meshpacks"
local sources: { [string]: { [string]: string } } = {}

PackFixture.expect = nil :: any
PackFixture.error = nil :: string?

-- Generates and reads the packs; false (with PackFixture.error) without Python or numpy.
function PackFixture.load(): boolean
	if PackFixture.expect or PackFixture.error then
		return PackFixture.expect ~= nil
	end
	local out = OUT .. "/" .. tostring(math.floor(os.clock() * 1e6)) .. "-" .. tostring(math.random(1, 1e9))
	local result = process.exec("python3", { "tests/specs/vehicle/support/demo_pack.py", out })
	if not result.ok then
		PackFixture.error = result.stderr
		return false
	end
	for _, id in { "demo", "civ_sedan", "big", "detailed", "equipment" } do
		sources[id] = {}
		for _, file in fs.readDir(out .. "/" .. id) do
			sources[id][string.gsub(file, "%.luau$", "")] = fs.readFile(out .. "/" .. id .. "/" .. file)
		end
	end
	PackFixture.expect = luau.load(fs.readFile(out .. "/expect.luau"))()
	fs.removeDir(out)
	return true
end

-- The pack `id` as a ModuleScript called `name` under ReplicatedStorage.Shared.CarMeshes.
function PackFixture.install(env: any, id: string, name: string?): any
	local shared = env.find("ReplicatedStorage/Shared")
	local folder = shared:FindFirstChild("CarMeshes")
	if not folder then
		folder = roblox.Instance.new("Folder")
		folder.Name = "CarMeshes"
		folder.Parent = shared
	end
	local old = folder:FindFirstChild(name or id)
	if old then
		old:Destroy()
	end
	local pack = roblox.Instance.new("ModuleScript")
	pack.Name = name or id
	pack.Source = sources[id].init
	for file, text in sources[id] do
		if file ~= "init" then
			local chunk = roblox.Instance.new("ModuleScript")
			chunk.Name = file
			chunk.Source = text
			chunk.Parent = pack
		end
	end
	pack.Parent = folder
	return pack
end

return PackFixture
