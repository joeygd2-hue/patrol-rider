--!strict
--[[
	GarageUiController — the motor pool and customization screen.

		browse      tier filters and search over a grid of car cards with
		            ViewportFrame thumbnails (ACTIVE / OWNED / price / rank
		            gate); the showroom: a turning preview (UI/GaragePreview),
		            brand, tier, five stat bars with real figures and deltas
		            against the active vehicle, one primary action: BUY
		            (PurchaseVehicle) or SET AS ACTIVE (SelectVehicle)
		customize   slot tabs, items with price / rank / pass / owned state;
		            picking an item previews it at once and adds unowned items
		            to the cart; BUY & APPLY buys the cart (PurchaseItem each)
		            then saves the loadout (ApplyLoadout); REVERT ALL; plate
		            text (SetPlateText, filtered by the server)

	Every purchase and save goes through the garage remotes; the server
	decides, the screen only reports the outcome. Remote calls run in their
	own threads; `busy` blocks double submits.

		GarageUiController.open(onClose?) / .close() / .isOpen()
		GarageUiController.selectVehicle(id); .setTier(n); .customize()
		GarageUiController.pickItem(itemId); .checkout(); .revert()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local GarageCustomViews = require(UI.GarageCustomViews)
local GaragePreview = require(UI.GaragePreview)
local GarageViews = require(UI.GarageViews)
local MenuViews = require(UI.MenuViews)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)

local log = Log.scope("Garage")

local GarageUiController = { Priority = 85 }

GarageUiController.SPIN_RATE = 0.25 -- radians per second of the preview turntable

local Color = Theme.Color

local ERROR_TEXT: { [string]: string } = {
	insufficient_funds = "Not enough credits.",
	locked = "Your rank is too low for this yet.",
	owned = "You already own this.",
	not_owned = "You need to own this vehicle first.",
	pass_required = "This needs a game pass.",
	busy = "Still working on the last request.",
	no_profile = "Your profile is still loading.",
	unknown_item = "That item no longer exists.",
	unknown_vehicle = "That vehicle no longer exists.",
}

local gui: ScreenGui? = nil
local shell: MenuViews.Shell? = nil
local view: GarageViews.View? = nil
local isOpen = false
local onCloseCallback: (() -> ())? = nil
local tier = 1
local selectedId = VehicleCatalog.starterIds[1]
local mode = "browse"
local slotId: string? = nil
local draft: Types.Loadout = {}
local cart: { string } = {}
local busy = false
local spin = 0
local query = ""
local slotIds: { string } = {}
local itemIds: { string? } = {}

local function errorText(code: any): string
	if type(code) == "string" then
		return ERROR_TEXT[code] or ("Request failed (" .. code .. ").")
	end
	return "No answer from the server. Try again."
end

local function profile(): Types.PublicProfile?
	return ProfileController.get()
end

local function owns(id: string): boolean
	local p = profile()
	return p ~= nil and p.vehicles[id] ~= nil
end

local function ownsItem(itemId: string): boolean
	local p = profile()
	local item = Customization.getItem(itemId)
	return item ~= nil and (item.price == 0 or (p ~= nil and p.items[itemId] == true))
end

local function setMessage(text: string, color: Color3?)
	local v = view
	if v then
		v.message.Text = text
		v.message.TextColor3 = color or Color.Warning
	end
end

local function loadoutFor(id: string): Types.Loadout
	local p = profile()
	local def = VehicleCatalog.get(id)
	if p and p.vehicles[id] then
		return table.clone(p.vehicles[id].loadout)
	end
	return if def then Customization.defaultLoadout(def) else {}
end

--------------------------------------------------------------------------
-- Preview
--------------------------------------------------------------------------

local function plateOf(id: string): string?
	local p = profile()
	return if p and p.vehicles[id] then p.vehicles[id].plate else nil
end

local function rebuildPreview(id: string, loadout: Types.Loadout)
	local v = view
	local def = VehicleCatalog.get(id)
	if v and def then
		GaragePreview.show(v.viewport, v.camera, def, loadout, plateOf(id), spin)
	end
end

--------------------------------------------------------------------------
-- Rendering
--------------------------------------------------------------------------

local function cardTag(def: VehicleCatalog.VehicleDef, p: Types.PublicProfile?): (string, Color3)
	if p and p.activeVehicle == def.id then
		return "ACTIVE", Theme.readable(Color.Progress)
	elseif p and p.vehicles[def.id] then
		return "OWNED", Color.Money
	elseif p and p.rank < def.unlockRank then
		return "RANK " .. def.unlockRank, Color.TextDim
	end
	return if def.price > 0 then Format.credits(def.price) else "FREE", Color.Money
end

-- True when a car matches the search box (name, brand, class or tier name).
function GarageUiController.matches(def: VehicleCatalog.VehicleDef, text: string): boolean
	local trimmed = string.gsub(text, "^%s*(.-)%s*$", "%1")
	local needle = string.lower(trimmed)
	if needle == "" then
		return true
	end
	local hay = string.lower(def.name .. " " .. def.class .. " " .. (GarageViews.TIER_NAMES[def.tier] or ""))
	return string.find(hay, needle, 1, true) ~= nil
end

local function renderCards()
	local v = view
	if not v then
		return
	end
	local p = profile()
	local searching = string.find(query, "%S") ~= nil
	for index, button in v.tiers do
		GarageCustomViews.setTab(button, not searching and index == tier)
	end
	for _, def in VehicleCatalog.all() do
		local card = v.cards[def.id]
		local shown = if searching then GarageUiController.matches(def, query) else def.tier == tier
		card.button.Visible = shown
		local maker, model = GarageViews.brand(def)
		card.brand.Text = maker
		card.name.Text = model
		card.detail.Text = string.upper(def.class)
		local text, color = cardTag(def, p)
		card.tag.Text = text
		card.tag.TextColor3 = color
		local selected = def.id == selectedId
		card.button.BackgroundColor3 = if selected then Color.PanelHover else Color.PanelRaised
		local rim = card.button:FindFirstChildOfClass("UIStroke")
		if rim then
			rim.Color = if selected then Color.Go else Color.Stroke
			rim.Transparency = if selected then 0 else 0.86
			rim.Thickness = if selected then 2 else 1
		end
		if shown then
			GaragePreview.thumb(card, def, loadoutFor(def.id), plateOf(def.id))
		end
	end
end

local function renderDetails()
	local v = view
	local def = VehicleCatalog.get(selectedId)
	if not v or not def then
		return
	end
	local p = profile()
	local maker = GarageViews.brand(def)
	v.brand.Text = maker
	v.tierPill.Text = string.format("TIER %d  ·  %s", def.tier, GarageViews.TIER_NAMES[def.tier] or "")
	v.name.Text = string.upper(def.name)
	v.class.Text = string.format("%s  ·  %s", string.upper(def.class), def.drivetrain)
	v.blurb.Text = def.description
	local active = if p then VehicleCatalog.get(p.activeVehicle) else nil
	local unit = Format.unit(ProfileController.getSetting("speedUnit"))
	for _, stat in GarageViews.STATS do
		local row = v.stats[stat.key]
		local line = GarageViews.statLine(def, stat.key, unit)
		row.value.Text = line.text
		local delta = if active and active.id ~= def.id
			then line.raw - GarageViews.statLine(active, stat.key, unit).raw
			else 0
		row.delta.Text = GarageViews.deltaText(delta)
		local better = if stat.higher then delta > 0 else delta < 0
		row.delta.TextColor3 = if better then Color.Money else Theme.readable(Color.Danger)
		row.bar.set(math.clamp(line.fraction, 0, 1), if delta ~= 0 and not better then Color.Warning else Color.Money)
	end
	local owned = p ~= nil and p.vehicles[def.id] ~= nil
	local isActive = owned and p ~= nil and p.activeVehicle == def.id
	local locked = p ~= nil and p.rank < def.unlockRank
	local affordable = p ~= nil and p.credits >= def.price
	if owned then
		v.gate.Text = if isActive then "ACTIVE VEHICLE" else "OWNED"
		v.gate.TextColor3 = Color.Money
	elseif locked then
		v.gate.Text = "REQUIRES " .. string.upper(RankMath.title(def.unlockRank))
		v.gate.TextColor3 = Color.TextDim
	else
		v.gate.Text = if def.price > 0 then Format.credits(def.price) else "FREE"
		v.gate.TextColor3 = if affordable then Color.Money else Theme.readable(Color.Danger)
	end
	-- one primary action: BUY, else SET AS ACTIVE; CUSTOMIZE once owned
	v.buy.Visible = not owned
	v.buy.Active = not locked and affordable and not busy
	v.buy.BackgroundTransparency = if v.buy.Active then 0 else 0.6
	Components.setButton(v.buy, if locked then "LOCKED" else "BUY  " .. Format.credits(def.price))
	v.selectButton.Visible = owned and not isActive
	v.customize.Visible = owned and mode == "browse"
	v.customize.Size = if isActive then UDim2.new(0.7, 0, 1, 0) else UDim2.new(0, 164, 1, 0)
end

local function renderCustom()
	local v = view
	local def = VehicleCatalog.get(selectedId)
	if not v or not def then
		return
	end
	slotId = GarageCustomViews.render(v :: any, def, profile(), {
		slotId = slotId,
		slotIds = slotIds,
		itemIds = itemIds,
		draft = draft,
		cart = cart,
		owns = ownsItem,
	})
end

-- Redraws the whole screen.
function GarageUiController.refresh()
	local v = view
	local p = profile()
	if not v then
		return
	end
	v.credits.Text = if p then Format.credits(p.credits) else ""
	renderCards()
	renderDetails()
	v.browsePanel.Visible = mode == "browse"
	v.customPanel.Visible = mode == "custom"
	if mode == "custom" then
		renderCustom()
	end
	rebuildPreview(selectedId, if mode == "custom" then draft else loadoutFor(selectedId))
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------

-- Filters the grid by name / brand / class across every tier ("" = tiers again).
function GarageUiController.search(text: string)
	if text == query then
		return
	end
	query = text
	GarageUiController.refresh()
end

function GarageUiController.setTier(value: number)
	query = ""
	local v = view
	if v and v.search.Text ~= "" then
		v.search.Text = ""
	end
	tier = math.clamp(value, 1, 5)
	for _, def in VehicleCatalog.all() do
		if def.tier == tier then
			selectedId = def.id
			break
		end
	end
	mode = "browse"
	AudioController.playUi("click")
	GarageUiController.refresh()
end

function GarageUiController.selectVehicle(id: string)
	local def = VehicleCatalog.get(id)
	if not def then
		return
	end
	selectedId = id
	tier = def.tier
	mode = "browse"
	setMessage("")
	AudioController.playUi("click")
	GarageUiController.refresh()
end

local function call(remote: string, ...: any): (boolean, any, any)
	local ok, accepted, detail = Net.call(remote, ...)
	return ok and accepted == true, detail, accepted
end

local function runBusy(work: () -> ())
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local ok, err = pcall(work)
		busy = false
		if not ok then
			log.warn("garage action failed: %s", tostring(err))
		end
		GarageUiController.refresh()
	end)
end

function GarageUiController.buy()
	local id = selectedId
	runBusy(function()
		local ok, code = call("PurchaseVehicle", id)
		if ok then
			AudioController.playUi("purchase")
			setMessage("Added to your garage.", Color.Success)
		else
			AudioController.playUi("error")
			setMessage(errorText(code))
		end
	end)
end

function GarageUiController.makeActive()
	local id = selectedId
	runBusy(function()
		local ok, code = call("SelectVehicle", id)
		AudioController.playUi(if ok then "confirm" else "error")
		setMessage(if ok then "Active vehicle set." else errorText(code), if ok then Color.Success else nil)
	end)
end

function GarageUiController.customize()
	if not owns(selectedId) then
		return
	end
	mode = "custom"
	draft = loadoutFor(selectedId)
	table.clear(cart)
	setMessage("")
	GarageUiController.refresh()
end

function GarageUiController.setSlot(id: string)
	slotId = id
	AudioController.playUi("click")
	GarageUiController.refresh()
end

-- Previews an item and puts it in the cart when it still has to be bought.
function GarageUiController.pickItem(itemId: string)
	local item = Customization.getItem(itemId)
	if not item or mode ~= "custom" then
		return
	end
	draft[item.slot] = item.id
	for index = #cart, 1, -1 do
		local existing = Customization.getItem(cart[index])
		if existing and existing.slot == item.slot then
			table.remove(cart, index)
		end
	end
	if not ownsItem(item.id) then
		table.insert(cart, item.id)
	end
	AudioController.playUi("click")
	GarageUiController.refresh()
end

function GarageUiController.revert()
	draft = loadoutFor(selectedId)
	table.clear(cart)
	setMessage("")
	GarageUiController.refresh()
end

-- Buys everything in the cart, then saves the loadout.
function GarageUiController.checkout()
	local id = selectedId
	local loadout = table.clone(draft)
	runBusy(function()
		while #cart > 0 do
			local itemId = cart[1]
			local ok, code = call("PurchaseItem", itemId)
			if not ok and code ~= "owned" then
				AudioController.playUi("error")
				setMessage(errorText(code))
				return
			end
			table.remove(cart, 1)
		end
		local ok, code = call("ApplyLoadout", id, loadout)
		AudioController.playUi(if ok then "purchase" else "error")
		setMessage(if ok then "Loadout saved." else errorText(code), if ok then Color.Success else nil)
	end)
end

function GarageUiController.setPlate(text: string)
	local id = selectedId
	runBusy(function()
		local ok, detail = call("SetPlateText", id, string.sub(text, 1, 8))
		if ok then
			AudioController.playUi("confirm")
			setMessage("Plate set: " .. tostring(detail), Color.Success)
		else
			AudioController.playUi("error")
			setMessage(errorText(detail))
		end
	end)
end

function GarageUiController.isOpen(): boolean
	return isOpen
end

function GarageUiController.getSelected(): string
	return selectedId
end

function GarageUiController.getCart(): { string }
	return table.clone(cart)
end

function GarageUiController.getDraft(): Types.Loadout
	return table.clone(draft)
end

-- Opens the garage on the active vehicle. `onClose` runs when Back is pressed.
function GarageUiController.open(onClose: (() -> ())?)
	local screen = gui
	if not screen then
		return
	end
	onCloseCallback = onClose
	isOpen = true
	local p = profile()
	if p and VehicleCatalog.get(p.activeVehicle) then
		selectedId = p.activeVehicle
	end
	tier = (VehicleCatalog.get(selectedId) :: VehicleCatalog.VehicleDef).tier
	mode = "browse"
	setMessage("")
	screen.Enabled = true
	GarageUiController.refresh()
	local v = view
	if v and InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = v.cards[selectedId].button
	end
end

-- Closes the garage (no callback).
function GarageUiController.close()
	local screen = gui
	if screen and isOpen then
		isOpen = false
		screen.Enabled = false
		GaragePreview.clear()
	end
end

function GarageUiController.Init(_self: any)
	local screen, root = Components.screen("Garage", { order = 52, enabled = false })
	gui = screen
	local page = MenuViews.screenShell(root, "Garage", "MOTOR POOL")
	page.frame.Visible = true
	shell = page
	local ids: { string } = {}
	for _, def in VehicleCatalog.all() do
		table.insert(ids, def.id)
	end
	view = GarageViews.build(page.content, ids)
end

function GarageUiController.Start(_self: any)
	local v = view :: GarageViews.View
	local page = shell :: MenuViews.Shell
	page.back.Activated:Connect(function()
		if mode == "custom" then
			mode = "browse"
			GarageUiController.refresh()
			return
		end
		GarageUiController.close()
		local callback = onCloseCallback
		if callback then
			callback()
		end
	end)
	for index, button in v.tiers do
		button.Activated:Connect(function()
			GarageUiController.setTier(index)
		end)
	end
	for id, card in v.cards do
		card.button.Activated:Connect(function()
			GarageUiController.selectVehicle(id)
		end)
	end
	v.buy.Activated:Connect(GarageUiController.buy)
	v.selectButton.Activated:Connect(GarageUiController.makeActive)
	v.customize.Activated:Connect(GarageUiController.customize)
	for index, tab in v.slotTabs do
		tab.Activated:Connect(function()
			local id = slotIds[index]
			if id then
				GarageUiController.setSlot(id)
			end
		end)
	end
	for index, row in v.items do
		row.button.Activated:Connect(function()
			local id = itemIds[index]
			if id then
				GarageUiController.pickItem(id)
			end
		end)
	end
	v.checkout.Activated:Connect(GarageUiController.checkout)
	v.revert.Activated:Connect(GarageUiController.revert)
	v.doneCustom.Activated:Connect(function()
		mode = "browse"
		GarageUiController.refresh()
	end)
	v.plateApply.Activated:Connect(function()
		GarageUiController.setPlate(v.plateBox.Text)
	end)
	ProfileController.Changed:Connect(function()
		if isOpen then
			GarageUiController.refresh()
		end
	end)
	v.search:GetPropertyChangedSignal("Text"):Connect(function()
		GarageUiController.search(v.search.Text)
	end)
	RunService.PreRender:Connect(function(dt: number)
		if not isOpen or not GaragePreview.getShowroom() or Motion.reduced() then
			return
		end
		spin = (spin + dt * GarageUiController.SPIN_RATE) % (2 * math.pi)
		GaragePreview.turn(spin)
	end)
end

return GarageUiController
