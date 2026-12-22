--!strict
--[[
	SceneReady — is the menu's picture complete? The loading screen stays up
	until it is, so nobody watches a city being put together.

		SceneReady.missing(): string?   -- what is still missing, nil when done

	In order: the server finished the city, the staging area has streamed in,
	the player's car stands there with its modelled body, and the buildings,
	trees and signs around it are up.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Controllers = script.Parent.Parent:WaitForChild("Controllers")
local CarMeshController = require(Controllers.CarMeshController)
local DecorController = require(Controllers.DecorController)
local DressingController = require(Controllers.DressingController)
local MenuScene = require(script.Parent.MenuScene)

local SceneReady = {}

function SceneReady.missing(): string?
	if workspace:GetAttribute(GameConfig.WorldAttributes.Ready) ~= true then
		return "city"
	elseif #CollectionService:GetTagged(WorldConfig.Staging.tag) == 0 then
		return "staging area"
	end
	local car = MenuScene.getCar()
	if not car then
		return "car"
	elseif CarMeshController.isPending(car) then
		return "car body"
	end
	local dressing = DressingController.getStats()
	if not dressing.ready or dressing.units == 0 or dressing.queued > 0 then
		return "buildings"
	elseif DecorController.getStats().queued > 0 then
		return "trees"
	end
	return nil
end

return SceneReady
