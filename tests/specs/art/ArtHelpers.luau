-- Shared helpers for the art specs: representative body specs for all seven
-- styles and a model-contract checker. Loaded with t.load("specs/art/ArtHelpers").

local roblox = require("@lune/roblox")
local Enum = roblox.Enum
local CFrame = roblox.CFrame

local ArtHelpers = {}

ArtHelpers.ALL_SLOTS = {
	"paint",
	"finish",
	"rims",
	"tires",
	"tint",
	"livery",
	"spoiler",
	"pushbar",
	"lightbar",
	"pattern",
	"lightcolor",
	"aux",
	"siren",
	"horn",
	"interior",
	"dash",
	"seats",
	"wheel",
	"plate",
	"setup",
}

-- Hand-built specs (not from the catalog) so the builder is tested on its
-- own terms: a typical car per style plus extremes.
ArtHelpers.SPECS = {
	sedan = {
		style = "sedan",
		length = 18.6,
		width = 6.8,
		height = 5.2,
		wheelbase = 10.6,
		trackFront = 5.7,
		trackRear = 5.7,
		wheelRadius = 1.2,
		wheelWidth = 0.9,
		rideHeight = 0.75,
	},
	compact = {
		style = "compact",
		length = 16.0,
		width = 6.2,
		height = 5.0,
		wheelbase = 9.4,
		trackFront = 5.25,
		trackRear = 5.2,
		wheelRadius = 1.1,
		wheelWidth = 0.8,
		rideHeight = 0.7,
	},
	suv = {
		style = "suv",
		length = 19.0,
		width = 7.1,
		height = 6.7,
		wheelbase = 10.8,
		trackFront = 6.0,
		trackRear = 6.0,
		wheelRadius = 1.42,
		wheelWidth = 1.0,
		rideHeight = 1.1,
	},
	muscle = {
		style = "muscle",
		length = 18.0,
		width = 7.0,
		height = 4.7,
		wheelbase = 10.4,
		trackFront = 5.9,
		trackRear = 6.0,
		wheelRadius = 1.28,
		wheelWidth = 1.05,
		rideHeight = 0.6,
	},
	sport = {
		style = "sport",
		length = 17.4,
		width = 6.8,
		height = 4.85,
		wheelbase = 10.2,
		trackFront = 5.8,
		trackRear = 5.8,
		wheelRadius = 1.25,
		wheelWidth = 1.0,
		rideHeight = 0.58,
	},
	gt = {
		style = "gt",
		length = 17.3,
		width = 7.0,
		height = 4.5,
		wheelbase = 10.1,
		trackFront = 6.0,
		trackRear = 6.05,
		wheelRadius = 1.3,
		wheelWidth = 1.1,
		rideHeight = 0.5,
	},
	super = {
		style = "super",
		length = 16.5,
		width = 7.3,
		height = 4.05,
		wheelbase = 9.6,
		trackFront = 6.1,
		trackRear = 6.3,
		wheelRadius = 1.32,
		wheelWidth = 1.25,
		rideHeight = 0.42,
	},
}

ArtHelpers.STYLES = { "sedan", "compact", "suv", "muscle", "sport", "gt", "super" }

-- A minimal VehicleDef for the builder (it reads id, body and slots).
function ArtHelpers.def(id, body, slots)
	return { id = id, body = body, slots = slots or ArtHelpers.ALL_SLOTS, audio = "v8_sedan" }
end

function ArtHelpers.parts(root)
	local list = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

function ArtHelpers.count(model)
	return #model:GetDescendants() + 1
end

-- Every rule of the drivable-car contract; returns a list of problems.
function ArtHelpers.contractProblems(model, anchors, budget)
	local problems = {}
	local function fail(msg)
		table.insert(problems, msg)
	end
	local chassis = model.PrimaryPart
	if not chassis or chassis.Name ~= "Chassis" then
		fail("PrimaryPart is not Chassis")
		return problems
	end
	if chassis.RootPriority ~= 127 then
		fail("Chassis RootPriority " .. tostring(chassis.RootPriority))
	end
	if chassis.Transparency ~= 1 then
		fail("Chassis is visible")
	end
	if model.ModelStreamingMode ~= Enum.ModelStreamingMode.Atomic then
		fail("not Atomic")
	end
	for _, name in { "DriveSeat", "Body", "Wheels", "Lightbar", "Lamps" } do
		if not model:FindFirstChild(name) then
			fail("missing child " .. name)
		end
	end
	for _, part in ArtHelpers.parts(model) do
		if part ~= chassis then
			if part.CanCollide then
				fail(part:GetFullName() .. " collides")
			end
			if not part.Massless then
				fail(part:GetFullName() .. " has mass")
			end
			if part.Anchored then
				fail(part:GetFullName() .. " anchored")
			end
			-- exactly one joint holds each part
			local joints = 0
			for _, child in part:GetChildren() do
				if (child:IsA("WeldConstraint") or child:IsA("Weld")) and child.Part1 == part then
					joints += 1
				end
			end
			if joints ~= 1 then
				fail(part:GetFullName() .. " has " .. joints .. " joints")
			end
		else
			if not part.CanCollide then
				fail("Chassis does not collide")
			end
			if part.Massless then
				fail("Chassis is massless")
			end
		end
	end
	local lamps = model:FindFirstChild("Lamps")
	for _, name in
		{
			"HeadL",
			"HeadR",
			"TailL",
			"TailR",
			"BrakeL",
			"BrakeR",
			"ReverseL",
			"ReverseR",
			"IndicatorFL",
			"IndicatorFR",
			"IndicatorRL",
			"IndicatorRR",
		}
	do
		local lamp = lamps and lamps:FindFirstChild(name)
		if not lamp or not lamp:IsA("BasePart") then
			fail("missing lamp " .. name)
		elseif lamp:GetAttribute("LampKind") == nil then
			fail("lamp without LampKind " .. name)
		end
	end
	for _, name in { "ClusterScreen", "DashScreen", "PlateFront", "PlateRear", "UnitNumber" } do
		if not model:FindFirstChild(name, true) then
			fail("missing " .. name)
		end
	end
	local wheels = model:FindFirstChild("Wheels")
	for name, anchor in anchors do
		local wheel = wheels and wheels:FindFirstChild(name)
		local hub = wheel and wheel:FindFirstChild("Hub")
		local mount = hub and hub:FindFirstChild("Mount")
		if not hub or wheel.PrimaryPart ~= hub then
			fail("wheel " .. name .. " without Hub PrimaryPart")
		elseif not mount or not mount:IsA("Weld") or mount.Part0 ~= chassis or mount.Part1 ~= hub then
			fail("wheel " .. name .. " without Mount weld")
		else
			if (mount.C0.Position - anchor).Magnitude > 1e-4 then
				fail("Mount C0 off anchor for " .. name)
			end
			local expected = (chassis.CFrame * CFrame.new(anchor)).Position
			if (hub.CFrame.Position - expected).Magnitude > 1e-4 then
				fail("hub off anchor for " .. name)
			end
			if hub.Transparency ~= 1 then
				fail("visible hub " .. name)
			end
		end
	end
	local count = ArtHelpers.count(model)
	if count > budget then
		fail("instance count " .. count .. " > " .. budget)
	end
	return problems
end

-- Name pairs ...L / ...R mirror each other about x = 0 (chassis space).
function ArtHelpers.symmetryProblems(model)
	local problems = {}
	local chassis = model.PrimaryPart
	local byName = {}
	for _, part in ArtHelpers.parts(model) do
		byName[part:GetFullName()] = part
	end
	for fullName, part in byName do
		local twin = nil
		local base = string.match(fullName, "^(.*)L$")
		if base then
			twin = byName[base .. "R"]
		end
		if not twin and string.find(fullName, "FL", 1, true) then
			twin = byName[(string.gsub(fullName, "FL", "FR"))]
		end
		if not twin and string.find(fullName, "RL", 1, true) then
			twin = byName[(string.gsub(fullName, "RL", "RR"))]
		end
		if twin and twin ~= part then
			local a = chassis.CFrame:PointToObjectSpace(part.CFrame.Position)
			local b = chassis.CFrame:PointToObjectSpace(twin.CFrame.Position)
			if math.abs(a.X + b.X) > 0.15 or math.abs(a.Y - b.Y) > 1e-3 or math.abs(a.Z - b.Z) > 1e-3 then
				table.insert(problems, fullName .. " not mirrored by " .. twin.Name)
			end
			if (part.Size - twin.Size).Magnitude > 1e-3 then
				table.insert(problems, fullName .. " size differs from " .. twin.Name)
			end
		end
	end
	return problems
end

return ArtHelpers
