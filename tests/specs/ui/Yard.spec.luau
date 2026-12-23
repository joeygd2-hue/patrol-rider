-- Leaderboard panels and the areas that open a page or start a mode, as the player's
-- client runs them. (Where they stand: world/Staging.spec.)

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	-- any panel with the board tag works; the lot itself has none now
	local BOARD_SIZE = t.newEnv({ side = "client" }).roblox.Vector3.new(29, 16.5, 0.7)
	local BOARDS = {
		{ board = "highway_combo", title = "TOP COMBOS", unit = "PASSES" },
		{ board = "highway", title = "BEST RUNS", unit = "POINTS" },
		{ board = "rank", title = "TOP OFFICERS", unit = "ARRESTS" },
		{ board = "timeattack.loop_sprint", title = "FASTEST LAPS", unit = "TIME" },
	}

	local function setup(answers: { [string]: any }?)
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = {} })
		local V, CF = ui.env.roblox.Vector3, ui.env.roblox.CFrame
		local Yard = ui.module("Config/YardConfig")
		local reads = {}
		ui.env.onInvoke("GetLeaderboard", function(id)
			table.insert(reads, id)
			local entries = (answers or {})[id]
			return true, entries ~= nil, entries, nil
		end)
		local parts = {}
		local function part(tag, position, size, attributes)
			local p = ui.env.roblox.Instance.new("Part")
			p.Size = size
			p.CFrame = CF.new(position)
			for name, value in attributes do
				p:SetAttribute(name, value)
			end
			p.Parent = ui.env.workspace
			p:AddTag(tag)
			table.insert(parts, p)
			return p
		end
		for index, spot in BOARDS do
			part(Yard.boards.tag, V.new(index * 40, 14, -60), BOARD_SIZE, {
				Board = spot.board,
				Title = spot.title,
				Unit = spot.unit,
			})
		end
		local area = part(Yard.zones.tag, V.new(0, 2.5, 500), Yard.zones.size, {
			Mode = "challenge",
			Variant = "rush_hour",
			Title = "PURSUIT CHALLENGE",
		})
		local sales = part(Yard.zones.tag, V.new(0, 2.5, 900), Yard.zones.size, {
			Menu = "garage",
			Title = "MHP FLEET SALES",
		})
		ui.profile()
		ui.start({ "ProfileController", "AudioController", "VehicleController", "ActivityController", "YardController" })
		return ui, parts, area, reads, sales
	end

	t.it("fills the boards one at a time and marks the player's own line", function()
		local ui, parts, _, reads = setup({
			highway_combo = {
				{ rank = 1, userId = 11, name = "Ace", value = 88 },
				{ rank = 2, userId = 900, name = "Officer", value = 41 },
			},
			["timeattack.loop_sprint"] = { { rank = 1, userId = 11, name = "Ace", value = 62.34 } },
			highway = {},
		})
		local Yard = ui.controller("YardController")
		ui.env.workspace.CurrentCamera.CFrame = ui.env.roblox.CFrame.new(80, 10, 0)
		ui.env.advance(0.1, 5)
		expect(#reads).toBe(1) -- not all at once: the remote has a rate limit
		ui.env.advance(0.1, math.ceil(Yard.READ_GAP * 4 / 0.1) + 5)
		expect(#reads).toBe(4)
		local combos = ui.find(parts[1], "Root")
		expect(ui.find(combos, "Title").Text).toBe("TOP COMBOS")
		expect(combos.Row1.PlayerName.Text).toBe("Ace")
		expect(combos.Row1.Value.Text).toBe("88")
		expect(combos.Row2.PlayerName.TextColor3).toEqual(ui.module("UI/Theme").Color.Go)
		expect(combos.Row3.Visible).toBe(false)
		expect(combos.Own.Text).toBe("YOU  #2   41")
		expect(combos.Note.Visible).toBe(false)
		expect(ui.find(parts[2], "Note").Text).toContain("BE THE FIRST")
		expect(ui.find(parts[3], "Note").Text).toContain("NOT AVAILABLE") -- the read failed
		expect(ui.find(parts[4], "Root").Row1.Value.Text).toBe("1:02.3")
		-- everything fits: ten rows, title and own line inside the panel
		local height = BOARD_SIZE.Y * ui.module("UI/YardBoards").PIXELS_PER_STUD
		local last = combos.Row10
		expect(last.Position.Y.Offset + last.Size.Y.Offset).toBeLessThan(height - 26 - 28)
		-- far away nothing is read again
		ui.env.workspace.CurrentCamera.CFrame = ui.env.roblox.CFrame.new(5000, 10, 0)
		ui.env.advance(0.25, 400)
		expect(#reads).toBe(4)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("opens the car list when the car stops in front of the showroom, once per visit", function()
		local ui, _, _, _, area = setup()
		local Yard = ui.module("Config/YardConfig")
		local spot
		for _, each in Yard.zones.list do
			spot = if each.menu then each else spot
		end
		expect(spot.menu).toBe("garage")
		ui.env.advance(0.1, 2)
		expect(ui.find(area, "ZoneDetail").Text).toBe("STOP HERE TO SEE THE CARS")
		local opened = {}
		ui.controller("MenuController").openPage = function(page)
			table.insert(opened, page)
			return true
		end
		local Vehicle = ui.controller("VehicleController")
		Vehicle.getState = function()
			return { speed = 0 }
		end
		Vehicle.getModel = function()
			return {
				GetPivot = function()
					return area.CFrame
				end,
			}
		end
		ui.env.advance(0.1, 40)
		expect(opened).toEqual({ "garage" })
	end)

	t.it("starts a mode when the car stops in its area, once per visit, and says why not", function()
		local ui, _, area = setup()
		local calls, code = {}, "rank"
		ui.env.onInvoke("StartActivity", function(mode, variant)
			table.insert(calls, mode .. "/" .. variant)
			return true, code == nil, code
		end)
		local Vehicle = ui.controller("VehicleController")
		local position = ui.env.roblox.CFrame.new(0, 2.5, 500)
		local state = { speed = 90 }
		Vehicle.getState = function()
			return state
		end
		Vehicle.getModel = function()
			return {
				GetPivot = function()
					return position
				end,
			}
		end
		local detail = ui.find(area, "ZoneDetail")
		ui.env.advance(0.1, 20)
		expect(#calls).toBe(0) -- driving through
		state.speed = 1
		ui.env.advance(0.1, 20)
		expect(calls).toEqual({ "challenge/rush_hour" })
		expect(detail.Text).toContain("NEEDS")
		ui.env.advance(0.1, 40)
		expect(#calls).toBe(1) -- still standing there
		position = ui.env.roblox.CFrame.new(100, 2.5, 500)
		ui.env.advance(0.1, 3)
		expect(detail.Text).toBe("STOP HERE TO START")
		position = ui.env.roblox.CFrame.new(0, 2.5, 500)
		code = nil
		ui.env.advance(0.1, 20)
		expect(#calls).toBe(2)
		expect(ui.env.errors()).toEqual({})
	end)
end
