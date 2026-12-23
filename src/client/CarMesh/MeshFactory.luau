--!strict
--[[
	MeshFactory — builds each mesh pack once and hands out its templates.

		MeshFactory.request(id, priority, callback)

	`callback(set)` runs when the pack's MeshParts exist (at once when they
	already do). It never runs for a car without a usable pack, so the
	part-built car simply stays. One worker thread builds one pack at a time,
	highest priority first, and gives the frame back after BUDGET seconds of
	work (`pace`).

	Three recipes, chosen by the id:
	  player cars    one MeshPart per pack part, grouped by Mesh/PartRoles;
	                 a mirrored brake caliper for the left side; probe rays
	                 for the accessories (MeshFit)
	  civ_<bodyId>   traffic: everything merged into at most ten parts that
	                 carry the lamp names TrafficController drives
	  kit_<name>     equipment for every car (Equipment.luau): one MeshPart per
	                 pack part, called "<item>.<piece>"

	Failures: a damaged pack loses only itself. When the engine refuses to
	make meshes at all (setting off, memory budget used up) the factory stops
	(`MeshFactory.stopped`), because every other pack would fail the same way.
	Either way one line is logged.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local Lamps = require(Shared.Vehicle.Parts.Lamps)
local Log = require(Shared.Core.Log)
local MeshPack = require(Shared.Vehicle.Mesh.MeshPack)
local PackLibrary = require(Shared.Vehicle.Mesh.PackLibrary)
local RoadKitConfig = require(Shared.Config.RoadKitConfig)
local PartRoles = require(Shared.Vehicle.Mesh.PartRoles)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local WorldConfig = require(Shared.Config.WorldConfig)
local MeshEngine = require(script.Parent.MeshEngine)
local MeshFit = require(script.Parent.MeshFit)

type Mesh = MeshPack.Mesh
type Pack = MeshPack.Pack
type Role = PartRoles.Role

export type Piece = {
	name: string, -- contract part name
	role: Role,
	template: MeshPart,
	offset: Vector3, -- centre of the mesh from its origin (build space or own pivot)
}
export type Set = {
	id: string,
	pieces: { Piece },
	quads: { [string]: MeshPack.Quad },
	pivots: { [string]: MeshPack.Empty }, -- moving parts
	empties: { [string]: Vector3 },
	hits: MeshFit.Hits,
	tyres: { [string]: Mesh }, -- kept for other rim sizes (RimSize)
	triangles: number,
}

local MeshFactory = {}

MeshFactory.BUDGET = 0.003 -- seconds of work per frame; higher: cars appear sooner, more hitching
MeshFactory.TRAFFIC_PREFIX = "civ_"
MeshFactory.KIT_PREFIX = "kit_"
MeshFactory.stopped = nil :: string? -- why no more meshes are built

local log = Log.scope("CarMeshes")

type Job = { id: string, priority: number, order: number, waiting: { (Set) -> () } }

local sets: { [string]: Set } = {}
local failed: { [string]: boolean } = {}
local jobs: { [string]: Job } = {}
local order = 0
local working = false
local sliceStart = 0

local function pace()
	if os.clock() - sliceStart >= MeshFactory.BUDGET then
		task.wait()
		sliceStart = os.clock()
	end
end

-- The engine's base64 decoder where it exists (much faster than the Luau one).
local decoderChosen = false
local function chooseDecoder()
	if decoderChosen then
		return
	end
	decoderChosen = true
	local function native(text: string, _pace: MeshPack.Pace?): buffer
		return (game :: any):GetService("EncodingService"):Base64Decode(buffer.fromstring(text))
	end
	local ok, sample = pcall(native, "AP8Q", nil)
	if ok and typeof(sample) == "buffer" and buffer.len(sample) == 3 and buffer.readu8(sample, 1) == 255 then
		MeshPack.base64 = native
	end
end

--------------------------------------------------------------------------
-- Recipes
--------------------------------------------------------------------------

type Draft = { set: Set, made: { MeshPart } }

-- Raised for problems that every other pack would hit too.
local ENGINE_MARK = "engine: "

local function addPiece(draft: Draft, name: string, role: Role, mesh: Mesh, redLens: boolean?)
	for _, part in MeshPack.split(mesh, nil, nil, pace) do
		local colored = part.colors ~= nil
		local middle, size = MeshPack.centre(part)
		-- a flat mesh has a zero-size axis, which a part cannot have
		size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
		local template, problem = MeshEngine.build(part, size, pace)
		if not template then
			error(ENGINE_MARK .. tostring(problem), 0)
		end
		table.insert(draft.made, template)
		template.Name = name
		template.Anchored = false
		template.CanCollide = false
		template.CanQuery = false
		template.CanTouch = false
		template.Massless = true
		template.CastShadow = role.shadow
		template.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
		template.Color = role.color
		template.Material = role.material
		template.Reflectance = role.reflectance
		template:SetAttribute("Skin", PartRoles.skinFor(role, colored))
		if role.panel then
			template:SetAttribute("Panel", role.panel)
		end
		local kind = if role.group == "lamp" then Lamps.kindOf(name) else nil
		if kind then
			Lamps.tag(template, kind)
			if redLens then
				template:SetAttribute("OnColor", Lamps.looks.brake.on)
				template:SetAttribute("OffColor", Lamps.looks.brake.off)
				template.Color = Lamps.looks.brake.off
			end
			if kind == "head" or kind == "tail" or kind == "brake" then
				template:AddTag(WorldConfig.Tags.WetReflect) -- streak on wet roads while lit
			end
		end
		table.insert(draft.set.pieces, { name = name, role = role, template = template, offset = middle })
		pace()
	end
end

local function buildCar(pack: Pack, draft: Draft)
	local def = VehicleCatalog.get(pack.id)
	local g = if def then Geometry.layout(def.body) else nil
	local probes = if g then MeshFit.probes(g) else {}
	local glassProbes = if g then MeshFit.glassProbes(g) else {}
	local probeList: { MeshPack.Probe }, glassList: { MeshPack.Probe } = {}, {}
	for _, entry in probes do
		table.insert(probeList, entry)
	end
	for _, entry in glassProbes do
		table.insert(glassList, entry)
	end
	for _, info in pack.data.parts do
		local role = PartRoles.get(info.name)
		if not role then
			log.warn("mesh pack %s: unknown part %s is drawn as trim", pack.id, info.name)
			role = PartRoles.get("Trim") :: Role
		end
		local found = role :: Role
		local mesh = MeshPack.read(pack, info.name, pace) :: Mesh
		if found.group == "quad" then
			draft.set.quads[info.name] = MeshPack.quad(mesh)
			continue
		end
		if found.skin == "paint" or info.name == "Trim" then
			MeshPack.probe(mesh, probeList, pace)
		elseif found.skin == "glass" then
			MeshPack.probe(mesh, glassList, pace)
		end
		if found.group == "moving" then
			local pivot = MeshPack.empty(pack, info.name)
			if not pivot then
				log.warn("mesh pack %s: %s has no pivot empty and is left out", pack.id, info.name)
				continue
			end
			draft.set.pivots[info.name] = pivot
		elseif info.name == "WheelCaliper" or info.name == "RearCaliper" then
			addPiece(draft, info.name .. "L", found, MeshPack.mirror(mesh))
		elseif info.name == "WheelTire" or info.name == "RearTire" then
			draft.set.tyres[info.name] = mesh
		end
		addPiece(draft, info.name, found, mesh, info.flags % 8 >= MeshPack.FLAG_RED)
	end
	MeshFit.collect(draft.set.hits, probes)
	MeshFit.collect(draft.set.hits, glassProbes)
end

-- Traffic: which merged part takes a pack part (nil: left out).
local TRAFFIC_PARTS: { [string]: string } = {
	Trim = "Trim",
	Metal = "Trim",
	Interior = "Trim",
	Glass = "Glass",
	HeadL = "Head",
	HeadR = "Head",
	TailL = "Tail",
	TailR = "Tail",
	BrakeL = "BrakeL",
	BrakeR = "BrakeR",
	IndicatorFL = "IndicatorL",
	IndicatorRL = "IndicatorL",
	IndicatorFR = "IndicatorR",
	IndicatorRR = "IndicatorR",
	ReverseL = "Trim",
	ReverseR = "Trim",
	WheelRim = "Wheels",
	WheelTire = "Wheels",
	RearRim = "Wheels",
	RearTire = "Wheels",
}
local PLAIN_COLOR: { [string]: Color3 } = {
	Trim = Color3.fromRGB(34, 35, 38),
	Metal = Color3.fromRGB(150, 152, 156),
	ReverseL = Color3.fromRGB(150, 154, 160),
	ReverseR = Color3.fromRGB(150, 154, 160),
	WheelRim = Color3.fromRGB(150, 152, 156),
	RearRim = Color3.fromRGB(150, 152, 156),
	WheelTire = Color3.fromRGB(28, 28, 30),
	RearTire = Color3.fromRGB(28, 28, 30),
}

-- The mesh moved to a wheel centre; left wheels are turned to face out.
local function placed(mesh: Mesh, at: Vector3, left: boolean): Mesh
	local s = if left then -1 else 1
	local vertices: { Vector3 }, normals: { Vector3 } = {}, {}
	for index, v in mesh.vertices do
		local n = mesh.normals[index]
		vertices[index] = at + Vector3.new(v.X * s, v.Y, v.Z * s)
		normals[index] = Vector3.new(n.X * s, n.Y, n.Z * s)
	end
	return { vertices = vertices, normals = normals, colors = mesh.colors, triangles = mesh.triangles }
end

local function buildTraffic(pack: Pack, draft: Draft)
	local groups: { [string]: { MeshPack.MergeItem } } = {}
	local names: { string } = {}
	local function add(group: string, mesh: Mesh, color: Color3?)
		if not groups[group] then
			groups[group] = {}
			table.insert(names, group)
		end
		table.insert(groups[group], { mesh = mesh, color = color })
	end
	for _, info in pack.data.parts do
		local name = info.name
		local role = PartRoles.get(name)
		-- one paint part; a pack that keeps its doors apart has them in another colour (parked patrol cars)
		local painted = role and role.skin == "paint"
		local group = if painted then (if name == "Body_door" then name else "Body") else TRAFFIC_PARTS[name]
		if not group then
			if name == "PlateRear" or name == "PlateFront" then
				draft.set.quads[name] = MeshPack.quad(MeshPack.read(pack, name, pace) :: Mesh)
			end
			continue
		end
		local mesh = MeshPack.read(pack, name, pace) :: Mesh
		if group == "Wheels" then
			local axles = if string.sub(name, 1, 4) == "Rear"
				then { "WheelRL", "WheelRR" }
				elseif pack.byName["Rear" .. string.sub(name, 6)] then { "WheelFL", "WheelFR" }
				else { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
			for _, axle in axles do
				local at = draft.set.empties[axle]
				if at then
					add(group, placed(mesh, at, string.sub(axle, 7, 7) == "L"), PLAIN_COLOR[name])
				end
				pace()
			end
		else
			add(group, mesh, PLAIN_COLOR[name])
		end
	end
	for _, group in names do
		local mesh = MeshPack.merge(groups[group])
		pace()
		local base = PartRoles.get(group)
		local role: Role = table.clone(base or PartRoles.get("Trim") :: Role)
		if group == "Body" or group == "Body_door" or group == "Glass" or Lamps.kindOf(group) then
			-- one colour set by the game: baked colours would multiply it
			mesh.colors = nil
		end
		if Lamps.kindOf(group) then
			role.group, role.skin = "lamp", "lamp"
		end
		role.near = false
		addPiece(draft, group, role, mesh)
	end
end

local function buildKit(pack: Pack, draft: Draft)
	local world = table.find(RoadKitConfig.packs, pack.id) ~= nil
	for _, info in pack.data.parts do
		if world and not RoadKitConfig.looks[info.name] then
			continue -- not on the map (RoadKitConfig.looks)
		end
		local piece = string.match(info.name, "%.(.+)$") or info.name
		local mesh = MeshPack.read(pack, info.name, pace) :: Mesh
		addPiece(draft, info.name, PartRoles.equipment(piece), mesh)
	end
end

--------------------------------------------------------------------------
-- Worker
--------------------------------------------------------------------------

local function buildSet(pack: Pack): (Set?, string?)
	local empties: { [string]: Vector3 } = {}
	for name in pack.data.empties do
		local empty = MeshPack.empty(pack, name)
		if empty then
			empties[name] = empty.position
		end
	end
	local set: Set = {
		id = pack.id,
		pieces = {},
		quads = {},
		pivots = {},
		empties = empties,
		hits = {},
		tyres = {},
		triangles = pack.data.triangles,
	}
	local draft: Draft = { set = set, made = {} }
	local function starts(prefix: string): boolean
		return string.sub(pack.id, 1, #prefix) == prefix
	end
	local recipe = if starts(MeshFactory.TRAFFIC_PREFIX)
		then buildTraffic
		elseif starts(MeshFactory.KIT_PREFIX) then buildKit
		else buildCar
	local ok, problem = pcall(recipe, pack, draft)
	if ok then
		return set, nil
	end
	for _, part in draft.made do
		part:Destroy()
	end
	return nil, tostring(problem)
end

local function nextJob(): Job?
	local best: Job? = nil
	for _, job in jobs do
		if
			best == nil
			or job.priority > best.priority
			or (job.priority == best.priority and job.order < best.order)
		then
			best = job
		end
	end
	return best
end

local function run()
	chooseDecoder()
	while not MeshFactory.stopped do
		local job = nextJob()
		if not job then
			break
		end
		sliceStart = os.clock()
		local started = sliceStart
		local pack = PackLibrary.get(job.id)
		local set, problem = nil, "the pack disappeared"
		if pack then
			set, problem = buildSet(pack)
		end
		jobs[job.id] = nil
		if set then
			sets[job.id] = set
			PackLibrary.release(job.id)
			log.info(
				"%s: %d mesh parts, %d triangles, ready after %.2f s%s",
				job.id,
				#set.pieces,
				set.triangles,
				os.clock() - started,
				if MeshEngine.opaque == false
					then " (live meshes, opaque content failed: " .. MeshEngine.opaqueProblem .. ")"
					else ""
			)
			for _, callback in job.waiting do
				task.spawn(callback, set)
			end
		else
			failed[job.id] = true
			local text = tostring(problem)
			if string.sub(text, 1, #ENGINE_MARK) == ENGINE_MARK then
				MeshFactory.stopped = string.sub(text, #ENGINE_MARK + 1)
				log.warn(
					"mesh cars are off, cars stay part-built (stopped at %s): %s. "
						.. "Needs the experience setting 'Allow Mesh / Image APIs'",
					job.id,
					MeshFactory.stopped :: string
				)
			else
				log.warn("mesh pack %s could not be built, keeping the part-built car: %s", job.id, text)
			end
		end
	end
	if MeshFactory.stopped then
		table.clear(jobs)
	end
	working = false
end

-- Pieces of one more mesh for a contract part, nil when the engine refuses.
-- May yield.
function MeshFactory.pieces(name: string, mesh: Mesh): { Piece }?
	local role = PartRoles.get(name)
	if not role or MeshFactory.stopped then
		return nil
	end
	local draft = { set = { pieces = {} }, made = {} }
	sliceStart = os.clock()
	local ok, problem = pcall(addPiece, draft :: any, name, role, mesh)
	if not ok then
		log.warn("%s in another size could not be built: %s", name, tostring(problem))
		return nil
	end
	return draft.set.pieces :: any
end

-- True when a pack exists for the id and may still be (or is) built.
function MeshFactory.has(id: string): boolean
	if sets[id] then
		return true
	end
	return MeshFactory.stopped == nil and not failed[id] and PackLibrary.get(id) ~= nil
end

-- The finished set, nil while it is not built.
function MeshFactory.get(id: string): Set?
	return sets[id]
end

-- Asks for the meshes of `id` (see header). Higher priorities build first.
function MeshFactory.request(id: string, priority: number, callback: (Set) -> ())
	local set = sets[id]
	if set then
		callback(set)
		return
	end
	if not MeshFactory.has(id) then
		return
	end
	local job = jobs[id]
	if not job then
		order += 1
		job = { id = id, priority = priority, order = order, waiting = {} }
		jobs[id] = job
	end
	job.priority = math.max(job.priority, priority)
	table.insert(job.waiting, callback)
	if not working then
		working = true
		task.defer(run)
	end
end

return MeshFactory
