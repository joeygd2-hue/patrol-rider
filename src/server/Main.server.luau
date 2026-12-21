--!strict
--[[
	Server entry point. Creates remotes, then boots every module in
	Server/Services through the Loader (Init by Priority, then Start).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Loader = require(Shared.Core.Loader)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)

Log.setLevel(GameConfig.Debug.LogLevel :: Log.Level)
local log = Log.scope("Server")

local started = os.clock()
Net.setup()

local services = Loader.loadFolder(script.Parent:WaitForChild("Services"))

local count = 0
for _ in services do
	count += 1
end
log.info("%s %s: %d services booted in %.2fs", GameConfig.GameName, GameConfig.Version, count, os.clock() - started)
