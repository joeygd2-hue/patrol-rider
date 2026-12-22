--!strict
--[[
	GarageUiController — the motor pool: every car of the catalog, the
	player's own cars, buying, test drives and spawning.

		browse      tier tabs (ALL first), brand and type filters and a search
		            over a grid of car cards with ViewportFrame thumbnails
		            (ACTIVE / OWNED / price / rank gate)
		showroom    a turning preview in the car's own paint, parts and style
		            (UI/GaragePreview), tier, five stat bars with real figures
		            and a tick and delta for the active car
		actions     BUY (PurchaseVehicle) and TEST DRIVE (TestDrive) for cars
		            not owned; SPAWN THIS VEHICLE (SelectVehicle, then
		            RequestDeploy) and CUSTOMIZE (BayController, the
		            customisation bay) for owned ones

	Opened from the menu, after training and from the garage terminals in the
	world. Everything goes through remotes; the server decides, the screen
	reports the outcome. Remote calls run in their own threads; `busy` blocks
	double submits. Gamepad: L1 / R1 step through the tiers, B goes back.

		GarageUiController.open(onClose?, onLeave?) / .close() / .isOpen()
		    -- onClose: BACK; onLeave: a car was spawned (default onClose)
		GarageUiController.selectVehicle(id); .setTier(n); .search(text)
		GarageUiController.buy() / .testDrive() / .spawn() / .customize()
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local GameConfig = require(Shared.Config.GameConfig)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local PackLibrary = require(Shared.Vehicle.Mesh.PackLibrary)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local Client = script.Parent.Parent
local UI = Client:WaitForChild("UI")
local BayEditor = require(Client.Bay.BayEditor)
local Components = require(UI.Components)
local Format = require(UI.Format)
local GaragePreview = require(UI.GaragePreview)
local GarageStats = require(UI.GarageStats)
local GarageViews = require(UI.GarageViews)
local Layout = require(UI.Layout)
local MenuScene = require(UI.MenuScene)
local MenuViews = require(UI.MenuViews)
local Motion = require(UI.Motion)
local RoadEntry = require(UI.RoadEntry)
local Theme = require(UI.Theme)

local ActivityUiController = require(script.Parent.ActivityUiController)
local AudioController = require(script.Parent.AudioController)
local BayController = require(script.Parent.BayController)
local CarMeshController = require(script.Parent.CarMeshController)
local DispatchUiController = require(script.Parent.DispatchUiController)
local HudController = require(script.Parent.HudController)
local InputController = require(script.Parent.InputController)
local MinimapController = require(script.Parent.MinimapController)
local NotificationController = require(script.Parent.NotificationController)
local ProfileController = require(script.Parent.ProfileController)
local RadarUiController = require(script.Parent.RadarUiController)
local TouchControlsController = require(script.Parent.TouchControlsController)

local log = Log.scope("Garage")

local GarageUiController = { Priority = 87 } -- after BayController, before the menu

GarageUiController.SPIN_RATE = 0.25 -- radians per second of the preview turntable

GarageUiController.PHONE_PIXELS = 500 -- viewport height below which the phone layout is used
GarageUiController.TOP_BAR = 58 -- pixels Roblox keeps at the top (framing of the showroom only)

local Color = Theme.Color
local TERMINAL_PROMPT = "GaragePrompt"

local gui: ScreenGui? = nil
local shell: MenuViews.Shell? = nil
local view: GarageViews.View? = nil
local tierNames: { string } = {}
local isOpen = false
local onCloseCallback: (() -> ())? = nil
local onLeaveCallback: (() -> ())? = nil
local tier = 0 -- 0 = every tier
local brand: string? = nil
local kind: string? = nil
local query = ""
local selectedId = VehicleCatalog.starterIds[1]
local compact = false -- phone layout
local busy = false
local spin = 0

local function profile(): Types.PublicProfile?
	return ProfileController.get()
end

local function setMessage(text: string, color: Color3?)
	local v = view
	if v then
		v.message.Text = text
		v.message.TextColor3 = color or Color.Warning
	end
end

-- What a car wears in the previews: the player's own looks, or stock.
local function wearOf(def: VehicleCatalog.VehicleDef): GaragePreview.Wear
	local p = profile()
	local owned = p and p.vehicles[def.id]
	if owned then
		return { loadout = Customization.worn(def, owned.loadout), style = owned.style or {}, plate = owned.plate }
	end
	return { loadout = Customization.defaultLoadout(def), style = {}, plate = nil }
end

--------------------------------------------------------------------------
-- Filters
--------------------------------------------------------------------------

-- True when a car matches the search box (name, class or tier name).
function GarageUiController.matches(def: VehicleCatalog.VehicleDef, text: string): boolean
	local trimmed = string.gsub(text, "^%s*(.-)%s*$", "%1")
	local needle = string.lower(trimmed)
	if needle == "" then
		return true
	end
	local names = if #tierNames > 0 then tierNames else GarageStats.tierNames()
	local hay = string.lower(def.name .. " " .. def.class .. " " .. (names[def.tier] or ""))
	return string.find(hay, needle, 1, true) ~= nil
end

local function shown(def: VehicleCatalog.VehicleDef): boolean
	if string.find(query, "%S") then
		return GarageUiController.matches(def, query)
	end
	return (tier == 0 or def.tier == tier)
		and (brand == nil or (GarageStats.brand(def)) == brand)
		and (kind == nil or GarageStats.kind(def) == kind)
end

--------------------------------------------------------------------------
-- Rendering
--------------------------------------------------------------------------

-- A car without a modelled body: on show, not for sale (the server refuses too).
local function comingSoon(def: VehicleCatalog.VehicleDef, p: Types.PublicProfile?): boolean
	return not PackLibrary.modelled(def.id) and not (p and p.vehicles[def.id])
end

local function cardTag(def: VehicleCatalog.VehicleDef, p: Types.PublicProfile?): (string, Color3)
	if p and p.activeVehicle == def.id then
		return "ACTIVE", Theme.readable(Color.Progress)
	elseif p and p.vehicles[def.id] then
		return "OWNED", Color.Money
	elseif comingSoon(def, p) then
		return "COMING SOON", Color.TextDim
	elseif p and p.rank < def.unlockRank then
		return "RANK " .. def.unlockRank, Color.TextDim
	end
	return if def.price > 0 then Format.credits(def.price) else "FREE", Color.Money
end

local function renderCards(v: GarageViews.View)
	local p = profile()
	local searching = string.find(query, "%S") ~= nil
	for index, tab in v.tiers do
		tab.style(if not searching and index == tier then "go" else "tab")
	end
	local stills: { GaragePreview.Still } = {}
	local count, ownedCount, total = 0, 0, 0
	for _, def in VehicleCatalog.all() do
		local card = v.cards[def.id]
		local visible = shown(def)
		total += 1
		ownedCount += if p and p.vehicles[def.id] then 1 else 0
		count += if visible then 1 else 0
		card.button.Visible = visible
		local _, model = GarageStats.brand(def)
		card.name.Text = if compact and #def.name > 20 then model else string.upper(def.name)
		card.detail.Text = tierNames[def.tier] or ""
		card.detail.TextColor3 = Theme.readable(GarageViews.tierColor(def.tier))
		local text, color = cardTag(def, p)
		card.tag.Text = text
		card.tag.TextColor3 = color
		local selected = def.id == selectedId
		card.button.BackgroundColor3 = if selected then Color.PanelHover else Color.PanelRaised
		card.rim.Color = if selected then Color.Go else Color.Stroke
		card.rim.Transparency = if selected then 0 else 0.86
		card.rim.Thickness = if selected then 2 else 1
		if visible and not comingSoon(def, p) then
			table.insert(stills, { card = card, def = def, wear = wearOf(def) })
		end
	end
	v.none.Visible = count == 0
	v.owned.Text = string.format("%d / %d CARS", ownedCount, total)
	GaragePreview.thumbs(stills)
end

local function setAction(button: TextButton, enabled: boolean, text: string)
	button.Active = enabled
	button.BackgroundTransparency = if enabled then 0 else 0.6
	Components.setButton(button, text)
end

local function renderStats(v: GarageViews.View, def: VehicleCatalog.VehicleDef, active: VehicleCatalog.VehicleDef?)
	local unit = Format.unit(ProfileController.getSetting("speedUnit"))
	local other = if active and active.id ~= def.id then active else nil
	for _, stat in GarageViews.STATS do
		local row = v.stats[stat.key]
		local line = GarageViews.statLine(def, stat.key, unit)
		local delta = 0
		row.tick.Visible = other ~= nil
		if other then
			local base = GarageViews.statLine(other, stat.key, unit)
			delta = line.raw - base.raw
			row.tick.Position = UDim2.new(math.clamp(base.fraction, 0, 1), 0, 0, 16)
		end
		row.value.Text = line.text
		row.delta.Text = GarageViews.deltaText(delta)
		local better = if stat.higher then delta > 0 else delta < 0
		row.delta.TextColor3 = if better then Color.Money else Theme.readable(Color.Danger)
		row.bar.set(math.clamp(line.fraction, 0, 1), if delta ~= 0 and not better then Color.Warning else Color.Money)
	end
	v.compare.Text = if other then "| " .. string.upper(other.name) else ""
end

local function renderDetails(v: GarageViews.View)
	local def = VehicleCatalog.get(selectedId)
	if not def then
		return
	end
	local p = profile()
	v.tierPill.Text = tierNames[def.tier] or ""
	v.tierPill.BackgroundColor3 = GarageViews.tierColor(def.tier)
	v.name.Text = string.upper(def.name)
	v.class.Text = string.format("TIER %d  ·  %s  ·  %s", def.tier, string.upper(def.class), def.drivetrain)
	v.blurb.Text = def.description
	renderStats(v, def, if p then VehicleCatalog.get(p.activeVehicle) else nil)

	local owned = p ~= nil and p.vehicles[def.id] ~= nil
	local locked = p ~= nil and p.rank < def.unlockRank
	local affordable = p ~= nil and p.credits >= def.price
	local soon = comingSoon(def, p)
	local price = if def.price > 0 then Format.credits(def.price) else "FREE"
	if owned then
		v.gate.Text = if p and p.activeVehicle == def.id then "ACTIVE VEHICLE" else "OWNED"
		v.gate.TextColor3 = Color.Money
	elseif soon then
		v.gate.Text = "STILL BEING BUILT"
		v.gate.TextColor3 = Color.TextDim
	elseif locked then
		v.gate.Text = string.format("REQUIRES %s  ·  %s", string.upper(RankMath.title(def.unlockRank)), price)
		v.gate.TextColor3 = Color.Warning
	else
		v.gate.Text = price
		v.gate.TextColor3 = if affordable then Color.Money else Theme.readable(Color.Danger)
	end
	-- one lime action, one quiet one beside it
	v.buy.Visible = not owned
	v.testDrive.Visible = not owned and not soon
	v.selectButton.Visible = owned
	v.customize.Visible = owned
	setAction(
		v.buy,
		not soon and not locked and affordable and not busy,
		if soon then "COMING SOON" elseif locked then "LOCKED" else "BUY  " .. price
	)
	setAction(v.selectButton, not busy, "SPAWN THIS VEHICLE")
end

-- The picture instead of the block-built car until its meshes are ready.
local standingIn: string? = nil
local function standIn(v: GarageViews.View)
	local car = GaragePreview.getShowroom()
	local id = if car and CarMeshController.isPending(car) then selectedId else nil
	if id ~= standingIn then
		standingIn = id
		GaragePreview.standIn(v.viewport, v.picture, selectedId, id ~= nil)
	end
end

-- Redraws the whole screen.
function GarageUiController.refresh()
	local v = view
	if not v then
		return
	end
	local p = profile()
	v.credits.Text = if p then Format.credits(p.credits) else ""
	renderDetails(v)
	if not isOpen then
		return
	end
	renderCards(v)
	local def = VehicleCatalog.get(selectedId)
	if def and comingSoon(def, p) then
		GaragePreview.empty()
		standIn(v)
	elseif def then
		GaragePreview.show(v.viewport, v.camera, def, wearOf(def), spin)
		standIn(v)
	end
end

--------------------------------------------------------------------------
-- Browsing
--------------------------------------------------------------------------

-- Filters the grid by name / class / tier over the whole catalog ("" = the
-- tabs and filters again).
function GarageUiController.search(text: string)
	if text ~= query then
		query = text
		GarageUiController.refresh()
	end
end

local function clearSearch()
	query = ""
	local v = view
	if v and v.search.Text ~= "" then
		v.search.Text = ""
	end
end

-- Shows one tier (0 = all of them) and clears the search box.
function GarageUiController.setTier(value: number)
	clearSearch()
	tier = math.clamp(value, 0, #tierNames)
	local v = view
	if v then
		v.list.CanvasPosition = Vector2.zero
	end
	AudioController.playUi("click")
	GarageUiController.refresh()
end

-- The tier tab shown, 0 for ALL.
function GarageUiController.getTier(): number
	return tier
end

-- Puts a car in the showroom.
function GarageUiController.selectVehicle(id: string)
	if not VehicleCatalog.get(id) then
		return
	end
	selectedId = id
	setMessage("")
	AudioController.playUi("click")
	GarageUiController.refresh()
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------

local function call(remote: string, ...: any): (boolean, any)
	local ok, accepted, detail = Net.call(remote, ...)
	return ok and accepted == true, detail
end

local function fail(code: any)
	AudioController.playUi("error")
	setMessage(BayEditor.errorText(code))
end

local function runBusy(work: () -> ())
	if busy then
		return
	end
	busy = true
	GarageUiController.refresh()
	task.spawn(function()
		local ok, err = pcall(work)
		busy = false
		if not ok then
			log.warn("garage action failed: %s", tostring(err))
		end
		GarageUiController.refresh()
	end)
end

-- Closes the screen because a car now stands on the road.
local function leaveForRoad()
	local callback = onLeaveCallback or onCloseCallback
	GarageUiController.close()
	if callback then
		callback()
	end
end

-- Buys the selected car with credits.
function GarageUiController.buy()
	local id = selectedId
	runBusy(function()
		local ok, code = call("PurchaseVehicle", id)
		if ok then
			AudioController.playUi("purchase")
			setMessage("Added to your garage.", Color.Success)
		else
			fail(code)
		end
	end)
end

-- Makes the selected car the active one and puts it on the road.
function GarageUiController.spawn()
	local id = selectedId
	runBusy(function()
		local p = profile()
		if not p or p.activeVehicle ~= id then
			local ok, code = call("SelectVehicle", id)
			if not ok then
				fail(code)
				return
			end
		end
		setMessage("Bringing your car round...", Color.TextDim)
		local ok, code = RoadEntry.go(function()
			return call("RequestDeploy", id)
		end, function()
			AudioController.playUi("confirm")
			setMessage("")
			leaveForRoad()
		end)
		if not ok then
			fail(code)
		end
	end)
end

-- Drives the selected car for a short time without owning it.
function GarageUiController.testDrive()
	local id = selectedId
	runBusy(function()
		setMessage("Bringing the car round...", Color.TextDim)
		local ok, detail = call("TestDrive", id)
		if not ok then
			fail(detail)
			return
		end
		AudioController.playUi("confirm")
		setMessage("")
		local def = VehicleCatalog.get(id)
		NotificationController.toast({
			kind = "info",
			title = "TEST DRIVE",
			body = string.format("%s for %s seconds.", if def then def.name else id, tostring(detail)),
		})
		leaveForRoad()
	end)
end

-- Rolls the selected car into the customisation bay; the garage comes back
-- when the bay closes.
function GarageUiController.customize()
	local p = profile()
	if busy or not isOpen or not p or not p.vehicles[selectedId] then
		return
	end
	local id, back, leave = selectedId, onCloseCallback, onLeaveCallback
	local active, page = MenuScene.getBlur()
	GarageUiController.close()
	local opened = BayController.open(id, function()
		MenuScene.setBlur(active, page)
		GarageUiController.open(back, leave)
		GarageUiController.selectVehicle(id)
	end)
	if not opened then
		GarageUiController.open(back, leave)
		GarageUiController.selectVehicle(id)
	end
end

--------------------------------------------------------------------------
-- Open / close
--------------------------------------------------------------------------

function GarageUiController.isOpen(): boolean
	return isOpen
end

-- Id of the car in the showroom.
function GarageUiController.getSelected(): string
	return selectedId
end

-- Fits the screen to the viewport: a phone cannot spare the wide margins.
local function arrange(v: GarageViews.View)
	local page = shell
	local viewport = Layout.viewport()
	compact = viewport.Y < GarageUiController.PHONE_PIXELS
	local side, over = if compact then 24 else 96, if compact then 16 else 96
	if page then
		page.frame.Size = UDim2.new(1, -side, 1, -over)
	end
	v.arrange(compact)
	-- content area: root minus the margins, the padding and the title row
	local root = viewport / math.max(Layout.current(), 0.01)
	GaragePreview.aspects = GarageViews.aspects(
		root.X - side - 2 * Theme.Space.xxl,
		root.Y - over - 2 * Theme.Space.xl - 60 - GarageUiController.TOP_BAR / math.max(Layout.current(), 0.01),
		compact
	)
end

-- Opens the garage on the active vehicle. `onClose` runs when Back is
-- pressed, `onLeave` when a car was spawned from here (default: onClose).
function GarageUiController.open(onClose: (() -> ())?, onLeave: (() -> ())?)
	local screen, v = gui, view
	if not screen or not v then
		return
	end
	onCloseCallback, onLeaveCallback = onClose, onLeave
	isOpen = true
	local p = profile()
	if p and VehicleCatalog.get(p.activeVehicle) then
		selectedId = p.activeVehicle
	end
	tier = 0
	clearSearch()
	v.brands.set(nil)
	v.kinds.set(nil)
	setMessage("")
	arrange(v)
	screen.Enabled = true
	GarageUiController.refresh()
	if InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = v.cards[selectedId].button
	end
end

-- Closes the garage (no callback).
function GarageUiController.close()
	local screen, v = gui, view
	if screen and v and isOpen then
		isOpen = false
		screen.Enabled = false
		v.brands.close()
		v.kinds.close()
		GaragePreview.clear()
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(screen) then
			GuiService.SelectedObject = nil
		end
	end
end

-- BACK: an open filter list first, then the screen.
function GarageUiController.back()
	local v = view
	if not v or not isOpen then
		return
	elseif v.brands.isOpen() or v.kinds.isOpen() then
		v.brands.close()
		v.kinds.close()
		return
	end
	AudioController.playUi("click")
	GarageUiController.close()
	local callback = onCloseCallback
	if callback then
		callback()
	end
end

local function setGameplayHidden(hidden: boolean)
	HudController.setHidden("motorpool", hidden)
	DispatchUiController.setHidden("motorpool", hidden)
	RadarUiController.setHidden("motorpool", hidden)
	MinimapController.setHidden("motorpool", hidden)
	ActivityUiController.setHidden("motorpool", hidden)
	TouchControlsController.setHidden("motorpool", hidden)
end

-- Opens the garage from a terminal in the world (ProximityPrompt).
function GarageUiController.openFromTerminal()
	if isOpen or BayController.isOpen() or not profile() then
		return
	end
	setGameplayHidden(true)
	GarageUiController.open(function()
		setGameplayHidden(false)
	end)
end

local function watchTerminal(terminal: Instance)
	local prompt = terminal:FindFirstChild(TERMINAL_PROMPT)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(player: Player)
			if player == Players.LocalPlayer then
				GarageUiController.openFromTerminal()
			end
		end)
	end
end

local function onInput(input: InputObject)
	if not isOpen then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
		local step = if key == Enum.KeyCode.ButtonR1 then 1 else -1
		GarageUiController.setTier((tier + step) % (#tierNames + 1))
	elseif key == Enum.KeyCode.ButtonB then
		GarageUiController.back()
	end
end

function GarageUiController.Init(_self: any)
	local screen, root = Components.screen("Garage", { order = 52, enabled = false })
	gui = screen
	local page = MenuViews.screenShell(root, "Garage", "MOTOR POOL")
	page.frame.Visible = true
	shell = page
	tierNames = GarageStats.tierNames()
	local ids: { string } = {}
	for _, def in VehicleCatalog.all() do
		table.insert(ids, def.id)
	end
	local function filter(apply: () -> ())
		clearSearch()
		apply()
		if isOpen then
			AudioController.playUi("click")
			GarageUiController.refresh()
		end
	end
	view = GarageViews.build(page.content, ids, tierNames, {
		brand = function(value: string?)
			filter(function()
				brand = value
			end)
		end,
		kind = function(value: string?)
			filter(function()
				kind = value
			end)
		end,
	})
end

function GarageUiController.Start(_self: any)
	local v = view :: GarageViews.View
	local page = shell :: MenuViews.Shell
	page.back.Activated:Connect(GarageUiController.back)
	for index, tab in v.tiers do
		tab.button.Activated:Connect(function()
			GarageUiController.setTier(index)
		end)
	end
	for id, card in v.cards do
		card.button.Activated:Connect(function()
			GarageUiController.selectVehicle(id)
		end)
	end
	v.buy.Activated:Connect(function()
		if v.buy.Active then
			GarageUiController.buy()
		end
	end)
	v.testDrive.Activated:Connect(GarageUiController.testDrive)
	v.selectButton.Activated:Connect(GarageUiController.spawn)
	v.customize.Activated:Connect(GarageUiController.customize)
	-- only one filter list at a time
	v.brands.button.Activated:Connect(function()
		v.kinds.close()
	end)
	v.kinds.button.Activated:Connect(function()
		v.brands.close()
	end)
	v.search:GetPropertyChangedSignal("Text"):Connect(function()
		GarageUiController.search(v.search.Text)
	end)
	ProfileController.Changed:Connect(function()
		if isOpen then
			GarageUiController.refresh()
		end
	end)
	UserInputService.InputBegan:Connect(onInput)
	for _, terminal in CollectionService:GetTagged(GameConfig.Tags.GarageTerminal) do
		watchTerminal(terminal)
	end
	CollectionService:GetInstanceAddedSignal(GameConfig.Tags.GarageTerminal):Connect(function(terminal: Instance)
		-- the prompt may replicate a moment after its kiosk
		terminal:WaitForChild(TERMINAL_PROMPT, 5)
		watchTerminal(terminal)
	end)
	RunService.PreRender:Connect(function(dt: number)
		if not isOpen then
			return
		end
		GaragePreview.step()
		if view then
			standIn(view)
		end
		if GaragePreview.getShowroom() and not Motion.reduced() then
			spin = (spin + dt * GarageUiController.SPIN_RATE) % (2 * math.pi)
			GaragePreview.turn(spin)
		end
	end)
end

return GarageUiController
