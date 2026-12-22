--!strict
--[[
	BayBuilds — the SAVED BUILDS and FIND BUILDS pages of the bay: their rows
	and what the row buttons ask the server. BayEditor owns the draft and
	passes itself in as `host`; the server resolves ownership and prices.

	SAVED  LOAD, SAVE (overwrite), NAME (rename to the text in the field),
	       SHARE (gives a code), DEL (asks once more)
	FIND   a code typed in, and the cars out on this server: VIEW puts the
	       build on the preview, USE fits what is owned, BUY adds the rest
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Net = require(Shared.Core.Net)
local BuildCode = require(Shared.Garage.BuildCode)
local Builds = require(Shared.Garage.Builds)
local Types = require(Shared.Types)

local Client = script.Parent.Parent
local UI = Client:WaitForChild("UI")
local BayKit = require(UI.Bay.BayKit)
local BayMenu = require(UI.Bay.BayMenu)
local BayView = require(UI.Bay.BayView)
local AudioController = require(Client:WaitForChild("Controllers").AudioController)

export type Host = {
	vehicleId: string,
	car: () -> Types.OwnedVehicle?,
	plan: (build: Types.BuildData, buyMissing: boolean) -> Builds.Plan,
	run: (work: () -> ()) -> (), -- one request at a time, redraws afterwards
	save: () -> boolean, -- sends an unsaved draft first
	fail: (code: any) -> (),
	say: (text: string, good: boolean?) -> (),
	reload: () -> (), -- draft again from the profile
	getViewing: () -> Types.PublicBuild?,
	setViewing: (build: Types.PublicBuild?) -> (),
	refresh: () -> (),
}

export type Pages = {
	rows: (page: string) -> { BayView.Row },
	open: (page: string) -> (),
	submit: (page: string, text: string) -> (),
	press: (page: string, index: number, button: string, text: string) -> (),
}

local BayBuilds = {}

-- One line about a build: parts fitted and the paint. Pure.
function BayBuilds.summary(build: Types.BuildData): string
	local parts = 0
	for _ in build.tuning do
		parts += 1
	end
	local paint = Customization.getItem(build.loadout.paint or "")
	local colour = if build.style.paint then "Custom paint" elseif paint then paint.name else "Standard paint"
	return if parts > 0 then string.format("%d of 8 parts  ·  %s", parts, colour) else colour
end

local function call(remote: string, ...: any): (boolean, any)
	local ok, accepted, detail = Net.call(remote, ...)
	return ok and accepted == true, detail
end

local function button(id: string, text: string, style: string?): BayView.RowButton
	return { id = id, text = text, style = style or "secondary" }
end

-- The two pages for one visit.
function BayBuilds.new(host: Host): Pages
	local id = host.vehicleId
	local results: { Types.PublicBuild } = {}
	local codes: { [string]: string } = {} -- build name -> share code of this visit
	local confirming = 0
	local pages = {} :: any

	local function saved(): { Types.SavedBuild }
		local owned = host.car()
		return if owned then owned.builds else {}
	end

	function pages.rows(page: string): { BayView.Row }
		local rows: { BayView.Row } = {}
		if page == "saved" then
			for index, build in saved() do
				local code = codes[build.name]
				table.insert(rows, {
					title = build.name,
					sub = if code then "CODE  " .. BuildCode.format(code) else BayBuilds.summary(build),
					color = if code then BayKit.Color.Owned else nil,
					buttons = {
						button("load", "LOAD", "go"),
						button("save", "SAVE"),
						button("name", "NAME"),
						button("share", "SHARE"),
						button("delete", if confirming == index then "SURE?" else "DEL", "danger"),
					},
				})
			end
			return rows
		end
		for _, build in results do
			local plan = host.plan(build, false)
			local buttons = {
				button("view", if host.getViewing() == build then "STOP" else "VIEW"),
				button("use", if plan.price > 0 then "USE MINE" else "USE", "go"),
			}
			if plan.price > 0 then
				table.insert(buttons, button("buy", "BUY " .. BayMenu.shortPrice(plan.price), "go"))
			end
			local made = VehicleCatalog.get(build.vehicleId)
			table.insert(rows, {
				title = build.name,
				sub = string.format("by %s  ·  %s", build.author, if made then made.name else build.vehicleId),
				buttons = buttons,
			})
		end
		return rows
	end

	-- Called when a page opens: FIND asks for the cars out on this server.
	function pages.open(page: string)
		confirming = 0
		if page ~= "find" then
			return
		end
		table.clear(results)
		task.spawn(function()
			local ok, list = call("ListBuilds")
			if not ok or type(list) ~= "table" then
				return
			end
			local known: { [string]: boolean } = {}
			for _, build in results do
				known[build.source] = true
			end
			for _, build in list :: { Types.PublicBuild } do
				if not known[build.source] then
					table.insert(results, build)
				end
			end
			host.refresh()
		end)
	end

	-- The text field: ADD a build, FIND a code.
	function pages.submit(page: string, text: string)
		host.run(function()
			if page == "saved" then
				if not host.save() then
					return
				end
				local ok, detail = call("SaveBuild", id, #saved() + 1, text)
				if ok then
					AudioController.playUi("confirm")
					host.say("Build saved.", true)
				else
					host.fail(detail)
				end
				return
			end
			local ok, detail = call("FindBuild", string.sub(text, 1, 16))
			if not ok then
				host.fail(detail)
				return
			end
			table.insert(results, 1, detail)
			AudioController.playUi("confirm")
			host.say("Found it. VIEW puts it on the car.", true)
		end)
	end

	local function pressSaved(index: number, name: string, text: string)
		local build = saved()[index]
		if not build then
			return
		elseif name == "delete" and confirming ~= index then
			confirming = index
			host.refresh()
			return
		end
		confirming = 0
		host.run(function()
			local ok, detail
			local done = ""
			if name == "load" then
				ok, detail = call("LoadBuild", id, index)
				done = "Build loaded."
			elseif name == "save" then
				if not host.save() then
					return
				end
				ok, detail = call("SaveBuild", id, index, build.name)
				done = "Slot overwritten."
			elseif name == "name" then
				ok, detail = call("RenameBuild", id, index, text)
				done = "Renamed."
			elseif name == "share" then
				ok, detail = call("ShareBuild", id, index)
				done = "Anyone can load it with this code."
				if ok then
					codes[build.name] = tostring(detail)
				end
			else
				ok, detail = call("DeleteBuild", id, index)
				done = "Deleted."
			end
			if not ok then
				host.fail(detail)
				return
			end
			if name == "load" then
				host.reload()
			end
			AudioController.playUi("confirm")
			host.say(done, true)
		end)
	end

	local function pressFound(index: number, name: string)
		local build = results[index]
		if not build then
			return
		elseif name == "view" then
			host.setViewing(if host.getViewing() == build then nil else build)
			return
		end
		host.run(function()
			local ok, detail = call("ApplyBuild", id, build.source, name == "buy")
			if not ok then
				host.fail(detail)
				return
			end
			host.reload()
			AudioController.playUi(if name == "buy" then "purchase" else "confirm")
			host.say("Build applied to your car.", true)
		end)
	end

	-- A row button; `text` is what stands in the field.
	function pages.press(page: string, index: number, name: string, text: string)
		if page == "saved" then
			pressSaved(index, name, text)
		else
			pressFound(index, name)
		end
	end

	return pages :: Pages
end

return BayBuilds
