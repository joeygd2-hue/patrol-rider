--!strict
--[[
	Client entry point. Boots every module in Client/Controllers through the
	Loader, then tells the server this client is ready for its initial state.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Loader = require(Shared.Core.Loader)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)

Log.setLevel(GameConfig.Debug.LogLevel :: Log.Level)
local log = Log.scope("Client")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local started = os.clock()
local controllers = Loader.loadFolder(script.Parent:WaitForChild("Controllers"))

local count = 0
for _ in controllers do
	count += 1
end
log.info("%d controllers booted in %.2fs", count, os.clock() - started)

-- Controllers connected their remote handlers during Init, so it is now
-- safe for the server to push initial state.
Net.fire("ClientReady")
