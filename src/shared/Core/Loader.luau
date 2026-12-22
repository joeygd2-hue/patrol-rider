--!strict
--[[
	Loader — boots a folder of singleton modules (server "Services", client
	"Controllers") with a two-phase lifecycle:

		Init(self)   synchronous, in ascending Priority; set up own state,
		             connect remotes. Do NOT call into other modules here.
		Start(self)  spawned after every Init finished; free to use others.

	A module that errors is reported and skipped so one broken system cannot
	take the whole game down. `onFailure(name, phase, message)` (optional) is
	called for every failure (phase "require", "Init" or "Start") so the caller
	can surface it (the server publishes it to clients as the BootError
	attribute on ReplicatedStorage).

	Module shape:
		local MyService = { Priority = 50 }
		function MyService.Init(self) end
		function MyService.Start(self) end
		return MyService
]]

local Log = require(script.Parent.Log)

local Loader = {}

local log = Log.scope("Loader")

type Entry = { name: string, module: any, priority: number }

export type Lifecycle = {
	Priority: number?,
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
}

export type FailureHandler = (name: string, phase: string, message: string) -> ()

function Loader.loadFolder(folder: Instance, onFailure: FailureHandler?): { [string]: any }
	local function fail(name: string, phase: string, message: string)
		log.error("%s.%s failed: %s", name, phase, message)
		if onFailure then
			local ok, err = pcall(onFailure, name, phase, message)
			if not ok then
				log.warn("failure handler errored: %s", tostring(err))
			end
		end
	end

	local modules: { ModuleScript } = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(modules, child)
		end
	end
	table.sort(modules, function(a: ModuleScript, b: ModuleScript): boolean
		return a.Name < b.Name
	end)

	local loaded: { Entry } = {}
	local byName: { [string]: any } = {}

	for _, moduleScript in modules do
		local ok, result = pcall(require, moduleScript)
		if ok and type(result) == "table" then
			local priority = (result :: any).Priority
			table.insert(loaded, {
				name = moduleScript.Name,
				module = result,
				priority = if type(priority) == "number" then priority :: number else 100,
			})
			byName[moduleScript.Name] = result
		else
			fail(moduleScript.Name, "require", tostring(result))
		end
	end

	table.sort(loaded, function(a: Entry, b: Entry): boolean
		if a.priority == b.priority then
			return a.name < b.name
		end
		return a.priority < b.priority
	end)

	for _, entry in loaded do
		local init = entry.module.Init
		if type(init) == "function" then
			local started = os.clock()
			local ok, err = pcall(init, entry.module)
			if not ok then
				fail(entry.name, "Init", tostring(err))
			else
				local elapsed = os.clock() - started
				if elapsed > 0.25 then
					log.warn("%s.Init took %.2fs", entry.name, elapsed)
				end
			end
		end
	end

	for _, entry in loaded do
		local start = entry.module.Start
		if type(start) == "function" then
			task.spawn(function()
				local ok, err = pcall(start, entry.module)
				if not ok then
					fail(entry.name, "Start", tostring(err))
				end
			end)
		end
	end

	return byName
end

return Loader
