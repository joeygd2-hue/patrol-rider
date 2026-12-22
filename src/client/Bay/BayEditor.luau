--!strict
--[[
	BayEditor — what the player is doing in the customisation bay: the page,
	the draft build, the part being looked at, and the requests to the server.

	  base     the car as saved                 (BayMenu.saved)
	  draft    base plus owned parts put on     -> SAVE SETTINGS when it differs
	  picked   a tile that is not owned yet     -> preview and BUY
	  viewing  someone else's build being shown (FIND BUILDS)

	The car on the ring always shows draft + picked (or the viewed build). The
	server checks every purchase and every save again; the editor only reports.

		local editor = BayEditor.new({ def, scene, rig })
		editor.attach(view)            -- handlers come from editor.handlers
		editor.setPage("engine"); editor.refresh()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Builds = require(Shared.Garage.Builds)
local Types = require(Shared.Types)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)

local Client = script.Parent.Parent
local UI = Client:WaitForChild("UI")
local Format = require(UI.Format)
local BayKit = require(UI.Bay.BayKit)
local BayMenu = require(UI.Bay.BayMenu)
local BayStats = require(UI.Bay.BayStats)
local BayView = require(UI.Bay.BayView)
local BayBuilds = require(script.Parent.BayBuilds)
local BayCamera = require(script.Parent.BayCamera)
local BayScene = require(script.Parent.BayScene)
local BaySounds = require(script.Parent.BaySounds)

local Controllers = Client:WaitForChild("Controllers")
local AudioController = require(Controllers.AudioController)
local ProfileController = require(Controllers.ProfileController)

local log = Log.scope("Bay")

export type Editor = {
	handlers: BayView.Handlers,
	attach: (view: BayView.View) -> (),
	setPage: (id: string) -> (),
	getPage: () -> string,
	pick: (index: number) -> (),
	action: () -> (),
	back: () -> boolean,
	spot: (id: string) -> (),
	refresh: () -> (),
	profileChanged: () -> (),
	step: (dt: number) -> (),
	isDirty: () -> boolean,
	leaveWarned: () -> boolean,
	current: () -> BayMenu.Draft,
	getDraft: () -> BayMenu.Draft,
	say: (text: string, good: boolean?) -> (),
	destroy: () -> (),
}

local BayEditor = {}

BayEditor.MESSAGE_SECONDS = 5
BayEditor.APPLIED_SECONDS = 2.5
BayEditor.DRESS_RATE = 0.08 -- while dragging a colour, seconds between repaints

BayEditor.ERRORS = {
	insufficient_funds = "Not enough credits.",
	locked = "Your rank is too low for this.",
	coming_soon = "This car is still being built. Check back soon.",
	not_owned = "You need to own this car first.",
	pass_required = "This needs a game pass.",
	busy = "Still working on the last request.",
	no_profile = "Your profile is still loading.",
	on_call = "Finish the call first.",
	no_vehicle = "Your car is not here.",
	no_bay = "The bay is not open here.",
	in_bay = "Your car is already in the bay.",
	cooldown = "Wait a moment before the next test drive.",
	no_build = "That slot is empty.",
	slots_full = "Every slot is used. Overwrite or delete a build.",
	bad_name = "Use letters, digits, spaces and dashes.",
	filtered = "That text is not allowed here.",
	filter_unavailable = "Text check is not available. Try again.",
	bad_code = "A code has 8 letters and digits.",
	not_found = "No build with that code.",
	store_unavailable = "Shared builds are not available right now.",
} :: { [string]: string }

-- Player-facing text of a server error code.
function BayEditor.errorText(code: any): string
	if type(code) == "string" then
		return BayEditor.ERRORS[code] or ("Request failed (" .. code .. ").")
	end
	return "No answer from the server. Try again."
end

local function call(remote: string, ...: any): (boolean, any)
	local ok, accepted, detail = Net.call(remote, ...)
	return ok and accepted == true, detail
end

local AUDIBLE = { exhaust = true, turbo = true, engine = true } :: { [string]: boolean } -- parts the engine note changes with

function BayEditor.new(options: {
	def: VehicleCatalog.VehicleDef,
	scene: BayScene.Scene,
	rig: BayCamera.Rig,
	exit: () -> (),
}): Editor
	local def, scene, rig = options.def, options.scene, options.rig
	local id = def.id
	local view: BayView.View? = nil
	local page = "performance"
	local first = ProfileController.get() :: Types.PublicProfile
	local base = BayMenu.saved(def, first)
	local draft = BayMenu.with(base, nil)
	local picked: BayMenu.Tile? = nil
	local tiles: { BayMenu.Tile } = {}
	local viewing: Types.PublicBuild? = nil
	local busy, alive = false, true
	local message, messageGood, messageUntil = "", false, 0
	local appliedUntil = 0
	local warned = false
	local dressIn: number? = nil
	local sounds = BaySounds.new(def)
	local editor = {} :: any
	local builds: BayBuilds.Pages

	local function profile(): Types.PublicProfile
		return ProfileController.get() or first
	end
	local function car(): Types.OwnedVehicle?
		return profile().vehicles[id]
	end
	local function context(): BayMenu.Context
		return { def = def, profile = profile(), draft = draft }
	end
	local function planOf(build: Types.BuildData, buyMissing: boolean): Builds.Plan
		return Builds.plan(def, build, BayMenu.owner(profile(), id), buyMissing)
	end

	-- What the car on the ring shows.
	function editor.current(): BayMenu.Draft
		if viewing then
			local plan = planOf(viewing, true)
			return { loadout = plan.loadout, tuning = plan.tuning, style = plan.style }
		end
		return BayMenu.with(draft, if picked then picked.action else nil)
	end
	function editor.getDraft(): BayMenu.Draft
		return draft
	end
	function editor.isDirty(): boolean
		local a, b, c = BayMenu.changes(base, draft)
		return a or b or c
	end

	local function dress()
		dressIn = nil
		local shown = editor.current()
		scene.dress(shown.loadout, shown.style, shown.tuning)
	end

	function editor.say(text: string, good: boolean?)
		message, messageGood = text, good == true
		messageUntil = os.clock() + BayEditor.MESSAGE_SECONDS
		editor.refresh()
	end

	-- One request at a time, in its own thread.
	local function run(work: () -> ())
		if busy then
			return
		end
		busy = true
		editor.refresh()
		task.spawn(function()
			local ok, err = pcall(work)
			busy = false
			if not ok then
				log.warn("bay request failed: %s", tostring(err))
			end
			if alive then
				editor.refresh()
			end
		end)
	end
	local function fail(code: any)
		AudioController.playUi("error")
		editor.say(BayEditor.errorText(code))
	end

	-- Sends the draft. True when everything was accepted.
	local function save(): boolean
		local sent = BayMenu.with(draft, nil)
		local loadoutChanged, tuningChanged, styleChanged = BayMenu.changes(base, sent)
		local requests: { { any } } = {}
		if loadoutChanged then
			table.insert(requests, { "ApplyLoadout", sent.loadout })
		end
		if tuningChanged then
			table.insert(requests, { "SetTuning", sent.tuning })
		end
		if styleChanged then
			table.insert(requests, { "SetStyle", sent.style })
		end
		for _, request in requests do
			local ok, code = call(request[1], id, request[2])
			if not ok then
				fail(code)
				return false
			end
		end
		base = sent
		warned = false
		return true
	end

	local function buy(tile: BayMenu.Tile)
		local action = tile.action
		run(function()
			local ok, code
			if action.category then
				ok, code = call("PurchaseTuning", id, action.category, action.stage)
			elseif action.option then
				local option = VehicleStyle.get(action.option)
				ok, code = call("PurchaseItem", if option then option.kit else "")
			else
				ok, code = call("PurchaseItem", action.item)
			end
			if not ok and code ~= "owned" then
				fail(code)
				return
			end
			draft = BayMenu.with(draft, action)
			if action.category then
				-- the server fits a bought part at once
				base = BayMenu.with(base, action)
			end
			picked = nil
			AudioController.playUi("purchase")
			editor.say(
				if action.category then tile.name .. " installed." else "Yours. Save to keep it on the car.",
				true
			)
			dress()
		end)
	end

	-- pages ------------------------------------------------------------------

	local function info(): any
		return BayMenu.page(page) :: any
	end
	local function colourOf(option: string): Color3
		local shown = editor.current()
		local color = VehicleStyle.color(option, VehicleStyle.value(shown.style, option))
		if color then
			return color
		end
		local item = Customization.getItem(shown.loadout[if option == "paint" then "paint" else "rims"] or "")
		local visual: { [string]: any } = if item and item.visual then item.visual else {}
		local fallback = if option == "paint" then visual.paint else visual.rim
		return if typeof(fallback) == "Color3" then fallback else Color3.new(1, 1, 1)
	end

	local function drawPage(v: BayView.View)
		local def2 = info()
		if def2.kind == "color" then
			v.showColor(colourOf(def2.option), VehicleStyle.SWATCHES)
		elseif def2.kind == "levels" then
			local shown = editor.current()
			local rows = {}
			for _, option in def2.options do
				local about = VehicleStyle.get(option) :: VehicleStyle.OptionDef
				table.insert(rows, {
					id = option,
					name = about.name,
					unit = if option == "sirenPitch" then "" else " dB",
					value = VehicleStyle.level(shown.style, option),
				})
			end
			v.showLevels(rows, VehicleStyle.LEVEL_MAX)
		elseif def2.kind == "text" then
			local owned = car()
			if page == "unit" then
				v.showField(
					"Up to 4 digits on the roof and doors",
					VehicleStyle.value(draft.style, "unit"),
					"1204",
					"SET"
				)
			else
				v.showField("Up to 8 characters", if owned then owned.plate else "", "MHP 204", "SET")
			end
		elseif def2.kind == "saved" then
			v.showRows(
				builds.rows("saved"),
				{ caption = "Name of the build", placeholder = "Night Shift", button = "ADD" }
			)
		elseif def2.kind == "find" then
			v.showRows(builds.rows("find"), { caption = "Build code", placeholder = "XXXX-XXXX", button = "FIND" })
		else
			tiles = BayMenu.tiles(context(), page)
			v.showTiles(tiles, if picked then picked.id else nil)
		end
	end

	local HINTS = {
		performance = "Every part changes how the car drives. Credits only.",
		saved = "SAVE overwrites the slot with the car as it is now.",
		find = "Builds of officers on this server are listed below.",
		underglow = "Lit only while you are off duty.",
		muffler = "Everyone near you hears it. One kit, every car.",
		exhaustSound = "Pop, throat and bass of the exhaust. Everyone near you hears it.",
		sirenSound = "Pitch and tone of your siren. Everyone near you hears it.",
	} :: { [string]: string }

	local function drawAction(v: BayView.View)
		local now = os.clock()
		local tile = picked
		if busy then
			v.setAction("WORKING...", "idle", false)
		elseif tile and (tile.state == "price" or tile.state == "earned") then
			local missing = tile.price - profile().credits
			if tile.state == "earned" then
				v.setAction("FIT FREE PART", "go", true)
			elseif missing > 0 then
				v.setAction("NEED " .. BayMenu.shortPrice(missing) .. " MORE", "idle", false)
			else
				v.setAction("BUY  " .. Format.credits(tile.price), "go", true)
			end
		elseif tile and tile.state == "locked" then
			v.setAction("LOCKED  ·  " .. tile.note, "idle", false)
		elseif tile and tile.state == "pass" then
			v.setAction("GAME PASS ITEM", "idle", false)
		elseif now < appliedUntil and not editor.isDirty() then
			v.setAction("TUNING APPLIED!", "go", true)
		else
			v.setAction("SAVE SETTINGS", if editor.isDirty() then "go" else "tab", true)
		end
		if message ~= "" and now < messageUntil then
			v.setDetail(message, if messageGood then BayKit.Color.Better else BayKit.Color.Worse)
		elseif tile then
			v.setDetail(tile.detail)
		else
			v.setDetail(HINTS[page] or HINTS[info().tab] or "Drag to look around. Tap a part to try it on.")
		end
	end

	function editor.refresh()
		local v = view
		if not v or not alive then
			return
		end
		local p = profile()
		local def2 = info()
		v.setTab(def2.tab)
		v.setTitle(def2.title)
		v.setBack(BayMenu.parent(page) ~= nil)
		v.setInfo(
			string.upper(def.name),
			string.format("TIER %d  ·  %s", def.tier, string.upper(def.class)),
			Format.credits(p.credits)
		)
		local showStats = def2.tab == "performance"
		if showStats then
			local unit = Format.unit(ProfileController.getSetting("speedUnit"))
			v.setStats(
				true,
				BayStats.figures(def, draft.tuning, unit),
				BayStats.figures(def, editor.current().tuning, unit)
			)
		else
			v.setStats(false)
		end
		drawPage(v)
		drawAction(v)
	end

	-- input --------------------------------------------------------------------

	function editor.setPage(target: string)
		local def2 = BayMenu.page(target)
		if not def2 or not BayMenu.fits(def, target) then
			return
		end
		page = target
		message = ""
		sounds.stop()
		if picked or viewing then
			picked, viewing = nil, nil
			dress()
		end
		scene.closeAll()
		if def2.shot == "engine" and scene.canOpen("hood") and not scene.isOpen("hood") then
			scene.toggle("hood")
		end
		scene.setLights(def2.lights == true)
		scene.showSpots(def2.shot ~= "cabin" and def2.shot ~= "wheel")
		rig.shot(def2.shot)
		editor.refresh()
		builds.open(target)
	end
	function editor.getPage(): string
		return page
	end
	-- One page up; false on a tab's first page.
	function editor.back(): boolean
		local parent = BayMenu.parent(page)
		if parent then
			AudioController.playUi("back")
			editor.setPage(parent)
			return true
		end
		return false
	end

	local function choose(tile: BayMenu.Tile)
		viewing = nil
		message = ""
		if tile.state == "owned" or tile.state == "equipped" then
			draft = BayMenu.with(draft, tile.action)
			picked = nil
			warned = false
		else
			picked = tile
		end
	end

	function editor.pick(index: number)
		local tile = tiles[index]
		if not tile or busy then
			return
		end
		AudioController.playUi("click")
		if tile.action.page then
			editor.setPage(tile.action.page)
			return
		end
		choose(tile)
		if tile.action.slot and tile.action.item then
			sounds.item(tile.action.slot, tile.action.item, editor.current().style)
		elseif tile.action.option == "muffler" or (tile.action.category and AUDIBLE[tile.action.category]) then
			local shown = editor.current()
			sounds.rev(shown.tuning, shown.style)
		end
		dress()
		editor.refresh()
	end

	function editor.action()
		if busy then
			return
		end
		local tile = picked
		if tile then
			if tile.state == "price" or tile.state == "earned" then
				buy(tile)
			end
			return
		end
		if not editor.isDirty() then
			return
		end
		run(function()
			if save() then
				AudioController.playUi("confirm")
				message = ""
				appliedUntil = os.clock() + BayEditor.APPLIED_SECONDS
			end
		end)
	end

	-- Hot spots on the car: open the panel and look at it.
	function editor.spot(spotId: string)
		AudioController.playUi("click")
		local opened = scene.toggle(spotId)
		if string.sub(spotId, 1, 4) == "door" then
			if opened or not scene.canOpen(spotId) then
				rig.shot("cabin")
				scene.showSpots(false)
			end
		elseif opened then
			rig.shot(if spotId == "hood" then "engine" else "trunk")
		else
			rig.shot((BayMenu.page(page) :: any).shot)
		end
	end

	local function submitField(text: string)
		if page == "unit" then
			if string.match(text, "^%d+$") == nil and text ~= "" or #text > VehicleStyle.UNIT_DIGITS then
				AudioController.playUi("error")
				editor.say("Use up to 4 digits.")
				return
			end
			choose({
				id = "unit",
				name = "Unit",
				state = "owned",
				price = 0,
				note = "",
				detail = "",
				action = { kind = "style", option = "unit", value = text },
			})
			dress()
			editor.refresh()
		elseif page == "plateText" then
			run(function()
				local ok, detail = call("SetPlateText", id, string.sub(text, 1, 8))
				if not ok then
					fail(detail)
					return
				end
				AudioController.playUi("confirm")
				for _, carrier in { "PlateFront", "PlateRear" } do
					VehicleBuilder.setText(scene.car, carrier, tostring(detail))
				end
				editor.say("Plate set: " .. tostring(detail), true)
			end)
		else
			builds.submit(page, text)
		end
	end

	local function colour(color: Color3, final: boolean)
		local option = info().option
		if info().kind ~= "color" or busy then
			return
		end
		local hex = string.upper(color:ToHex())
		local state, note, price = BayMenu.styleState(context(), option, hex)
		local kit = VehicleStyle.getKit((VehicleStyle.get(option) :: any).kit) :: VehicleStyle.KitDef
		choose({
			id = "mix",
			name = kit.name,
			state = state,
			price = price,
			note = note,
			detail = kit.name .. ":  " .. kit.blurb,
			action = { kind = "style", option = option, value = hex },
		})
		if final then
			dress()
		elseif not dressIn then
			dressIn = BayEditor.DRESS_RATE
		end
		local v = view
		if v then
			drawAction(v) -- the picker keeps its own state: no full redraw while dragging
		end
	end

	-- A sound slider: heard at once when it is let go.
	local function level(option: string, value: number, final: boolean)
		if info().kind ~= "levels" or busy then
			return
		end
		local text = string.format("%d", value)
		local state, note, price = BayMenu.styleState(context(), option, text)
		local kit = VehicleStyle.getKit((VehicleStyle.get(option) :: any).kit) :: VehicleStyle.KitDef
		choose({
			id = option,
			name = kit.name,
			state = state,
			price = price,
			note = note,
			detail = kit.name .. ":  " .. kit.blurb,
			action = { kind = "style", option = option, value = text },
		})
		if final then
			local shown = editor.current()
			if page == "sirenSound" then
				local item = Customization.getItem(shown.loadout.siren or "")
				local visual: { [string]: any } = if item and item.visual then item.visual else {}
				sounds.siren(visual.siren, shown.style)
			else
				sounds.rev(shown.tuning, shown.style)
			end
			editor.refresh()
		elseif view then
			drawAction(view)
		end
	end

	editor.handlers = {
		close = options.exit,
		back = function()
			editor.back()
		end,
		tab = function(target: string)
			AudioController.playUi("click")
			editor.setPage(target)
		end,
		tile = function(index: number)
			editor.pick(index)
		end,
		action = function()
			editor.action()
		end,
		field = submitField,
		row = function(index: number, name: string)
			local v = view
			local box = v and v.panel:FindFirstChild("Field", true)
			builds.press(page, index, name, if box and box:IsA("TextBox") then box.Text else "")
		end,
		color = colour,
		level = level,
	}

	function editor.attach(v: BayView.View)
		view = v
	end

	-- True once the player was told about unsaved changes; the first call tells.
	function editor.leaveWarned(): boolean
		if not editor.isDirty() or warned then
			return true
		end
		warned = true
		AudioController.playUi("error")
		editor.say("Not saved. Press X again to leave without saving.")
		return false
	end

	function editor.profileChanged()
		local dirty = editor.isDirty()
		base = BayMenu.saved(def, profile())
		if not dirty and not busy then
			draft = BayMenu.with(base, nil)
			dress()
		end
		editor.refresh()
	end

	function editor.step(dt: number)
		local pending = dressIn
		if pending then
			dressIn = pending - dt
			if pending - dt <= 0 then
				dress()
			end
		end
		local now = os.clock()
		sounds.step(dt)
		if (message ~= "" and now > messageUntil) or (appliedUntil > 0 and now > appliedUntil) then
			if now > messageUntil then
				message = ""
			end
			if now > appliedUntil then
				appliedUntil = 0
			end
			local v = view
			if v then
				drawAction(v)
			end
		end
	end

	function editor.destroy()
		alive = false
		sounds.stop()
	end

	builds = BayBuilds.new({
		vehicleId = id,
		car = car,
		plan = planOf,
		run = run,
		save = function(): boolean
			return not editor.isDirty() or save()
		end,
		fail = fail,
		say = editor.say,
		-- the draft again from the server's copy
		reload = function()
			base = BayMenu.saved(def, profile())
			draft = BayMenu.with(base, nil)
			picked, viewing, warned = nil, nil, false
			dress()
		end,
		getViewing = function(): Types.PublicBuild?
			return viewing
		end,
		setViewing = function(build: Types.PublicBuild?)
			viewing, picked = build, nil
			dress()
			editor.refresh()
		end,
		refresh = function()
			editor.refresh()
		end,
	})
	dress()
	return editor :: Editor
end

return BayEditor
