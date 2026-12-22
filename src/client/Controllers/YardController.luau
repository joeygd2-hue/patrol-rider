--!strict
--[[
	YardController — the live parts of the motor pool yard: the leaderboards on
	the islands (UI/YardBoards) and the glowing areas that start a mode, or open
	the car list in front of the showroom, when the player stops their car in
	one (Config/YardConfig boards and zones).

	Boards are read one at a time and only while the camera is near them: a
	board again after REFRESH seconds, never two reads within READ_GAP (the
	remote's rate limit). The server decides whether a mode may start.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RankMath = require(Shared.Progression.RankMath)
local Units = require(Shared.Core.Units)
local YardConfig = require(Shared.Config.YardConfig)
local ActivityController = require(script.Parent.ActivityController)
local AudioController = require(script.Parent.AudioController)
local MenuController = require(script.Parent.MenuController)
local VehicleController = require(script.Parent.VehicleController)
local YardBoards = require(script.Parent.Parent.UI.YardBoards)
local Activities = require(Shared.Config.Activities)

local YardController = { Priority = 70 }

YardController.REFRESH = 75 -- seconds before a board is read again
YardController.READ_GAP = 2.5 -- seconds between two reads
YardController.NEAR = 450 -- studs from the camera to a board worth reading
YardController.STOP_SPEED = Units.fromMph(6) -- slower than this in an area counts as stopped
YardController.STOP_SECONDS = 0.8

local INTERVAL = 0.1

type BoardEntry = { view: YardBoards.Board, id: string, readAt: number }
type ZoneEntry = {
	view: YardBoards.Zone,
	mode: string?, -- starts this mode ...
	variant: string?,
	menu: string?, -- ... or opens this page of the menu
	prompt: string,
	held: number,
	used: boolean,
}

local boards: { [BasePart]: BoardEntry } = {}
local zones: { [BasePart]: ZoneEntry } = {}
local clock = 0
local accumulator = 0
local lastRead = -math.huge
local reading = false
local starting = false

local PROMPT = "STOP HERE TO START"
local MENU_PROMPT = "STOP HERE TO SEE THE CARS"

local function watch(tag: string, added: (BasePart) -> (), removed: (BasePart) -> ())
	local function add(instance: Instance)
		if instance:IsA("BasePart") then
			added(instance)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(instance: Instance)
		removed(instance :: BasePart)
	end)
	for _, instance in CollectionService:GetTagged(tag) do
		add(instance)
	end
end

-- The board that has waited longest and is near the camera, if one is due.
local function due(): BoardEntry?
	local camera = workspace.CurrentCamera
	if not camera or reading or clock - lastRead < YardController.READ_GAP then
		return nil
	end
	local eye = camera.CFrame.Position
	local best: BoardEntry? = nil
	for panel, entry in boards do
		if
			clock - entry.readAt >= YardController.REFRESH
			and (panel.CFrame.Position - eye).Magnitude <= YardController.NEAR
			and (best == nil or entry.readAt < best.readAt)
		then
			best = entry
		end
	end
	return best
end

local function read(entry: BoardEntry)
	reading = true
	lastRead = clock
	entry.readAt = clock
	task.spawn(function()
		local ok, entries, ownRank = ActivityController.fetchBoard(entry.id)
		reading = false
		local player = Players.LocalPlayer
		YardBoards.fill(entry.view, if ok then entries else nil, if player then player.UserId else 0, ownRank)
	end)
end

-- What the player reads when the server says no.
function YardController.refusal(mode: string, code: string?): string
	if code == "rank" then
		local def = Activities.get(mode)
		return "NEEDS " .. string.upper(RankMath.title(if def then def.rankGate else 1))
	elseif code == "busy" then
		return "FINISH YOUR CALL FIRST"
	end
	return "NOT AVAILABLE RIGHT NOW"
end

local function start(entry: ZoneEntry)
	entry.used = true
	local mode = entry.mode
	if not mode then
		if entry.menu then
			MenuController.openPage(entry.menu)
		end
		return
	end
	starting = true
	entry.view.detail.Text = "STARTING"
	AudioController.playUi("confirm")
	task.spawn(function()
		local ok, code = ActivityController.start(mode, entry.variant)
		starting = false
		if ok then
			entry.view.detail.Text = entry.prompt
		else
			AudioController.playUi("error")
			entry.view.detail.Text = YardController.refusal(mode, code)
		end
	end)
end

local function inside(area: BasePart, position: Vector3): boolean
	local p = area.CFrame:PointToObjectSpace(position)
	return math.abs(p.X) <= area.Size.X / 2 and math.abs(p.Z) <= area.Size.Z / 2 and math.abs(p.Y) <= 12
end

-- Advances by `dt` seconds. Does not yield.
function YardController.step(dt: number)
	clock += dt
	local board = due()
	if board then
		read(board)
	end
	if next(zones) == nil then
		return
	end
	local state = VehicleController.getState()
	local model = VehicleController.getModel()
	for area, entry in zones do
		local within = model ~= nil and inside(area, model:GetPivot().Position)
		if not within then
			entry.held = 0
			if entry.used then
				entry.used = false
				if not starting then
					entry.view.detail.Text = entry.prompt
				end
			end
		elseif not entry.used and not starting and ActivityController.getState() == nil then
			local stopped = state ~= nil and math.abs(state.speed) <= YardController.STOP_SPEED
			entry.held = if stopped then entry.held + dt else 0
			if entry.held >= YardController.STOP_SECONDS then
				start(entry)
			end
		end
	end
end

function YardController.Init(_self: any) end

function YardController.Start(_self: any)
	watch(YardConfig.boards.tag, function(panel)
		local id = panel:GetAttribute("Board")
		if type(id) == "string" and not boards[panel] then
			boards[panel] = { view = YardBoards.board(panel), id = id, readAt = -math.huge }
		end
	end, function(panel)
		boards[panel] = nil
	end)
	watch(YardConfig.zones.tag, function(area)
		local mode, variant = area:GetAttribute("Mode"), area:GetAttribute("Variant")
		local menu = area:GetAttribute("Menu")
		if (type(mode) == "string" or type(menu) == "string") and not zones[area] then
			local view = YardBoards.zone(area)
			local prompt = if type(mode) == "string" then PROMPT else MENU_PROMPT
			view.detail.Text = prompt
			zones[area] = {
				view = view,
				mode = if type(mode) == "string" then mode else nil,
				menu = if type(menu) == "string" then menu else nil,
				prompt = prompt,
				variant = if type(variant) == "string" then variant else nil,
				held = 0,
				used = false,
			}
		end
	end, function(area)
		zones[area] = nil
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= INTERVAL then
			YardController.step(accumulator)
			accumulator = 0
		end
	end)
end

return YardController
