--!strict
--[[
	GameConfig — cross-cutting constants every system agrees on: names of
	tags, attributes, collision groups and folders, plus global switches.

	System-specific tuning lives in that system's own Config module
	(VehicleCatalog, TrafficConfig, IncidentConfig, Economy, ...).
]]

local GameConfig = {}

GameConfig.Version = "0.1.0"
GameConfig.GameName = "PATROLRIDER"
GameConfig.Department = "Meridian Highway Patrol"
GameConfig.DepartmentShort = "MHP"
GameConfig.City = "Meridian City"

-- Deterministic world seed. The city layout and road graph are generated
-- from it on the server and on every client, so they always agree.
GameConfig.WorldSeed = 20261221

-- Intended server size (set the same value in Game Settings > Places).
GameConfig.MaxPlayers = 24

-- Workspace folders created by the server at boot.
GameConfig.Folders = {
	World = "World", -- generated city geometry
	Vehicles = "Vehicles", -- player vehicles (server created, client simulated)
	Traffic = "Traffic", -- client-side rendered traffic (local to each client)
	Effects = "Effects", -- local visual effects
}

-- CollectionService tags.
GameConfig.Tags = {
	PlayerVehicle = "PlayerVehicle",
	TrafficCar = "TrafficCar",
	TrafficLight = "TrafficLight",
	StreetLight = "StreetLight",
	GarageTerminal = "GarageTerminal",
	Checkpoint = "Checkpoint",
}

-- Attributes on a player vehicle Model (server writes, everyone reads).
GameConfig.VehicleAttributes = {
	OwnerUserId = "OwnerUserId",
	VehicleId = "VehicleId",
	LightStage = "LightStage", -- 0 off, 1 rear/cruise, 2 code 2 (lights), 3 code 3 (lights + siren)
	SirenTone = "SirenTone", -- Config/Sirens tone id, "off" when silent
	Horn = "Horn", -- boolean
	TurnSignal = "TurnSignal", -- "off" "left" "right" "hazard" (Vehicle/TurnSignal)
	Plate = "Plate",
	Callsign = "Callsign",
	OdometerMiles = "OdometerMiles", -- miles this car has been driven, to 0.01 (Vehicle/Odometer)
}

-- Names inside a player vehicle Model (built by Shared/Vehicle/VehicleBuilder).
GameConfig.VehicleParts = {
	Root = "Chassis", -- PrimaryPart: the single collidable, mass-bearing body
	Seat = "DriveSeat", -- VehicleSeat the driver sits in
	Body = "Body", -- Model: visual body panels and interior
	Wheels = "Wheels", -- Model: FL, FR, RL, RR visual wheels
	Lightbar = "Lightbar", -- Model: emergency lighting modules
	Lamps = "Lamps", -- Model: head, tail, brake, reverse lamps
}

GameConfig.CollisionGroups = {
	Default = "Default",
	Vehicle = "Vehicle", -- player vehicle bodies
	VehicleDetail = "VehicleDetail", -- non-colliding vehicle visuals
	Traffic = "Traffic", -- client-rendered traffic bodies
	Character = "Character",
	Sensor = "Sensor", -- query-only volumes
}

-- Emergency lighting stages (LightStage attribute).
GameConfig.LightStage = {
	Off = 0,
	Cruise = 1,
	Code2 = 2,
	Code3 = 3,
}

-- Siren tone ids (SirenTone attribute). "off" is always valid. Audio for
-- each tone is mapped in Config/AudioManifest.
GameConfig.SirenTones = { "wail", "yelp", "phaser", "hilo" }

-- Studio / test switches. Never branch gameplay rules on these; they only
-- gate logging and data-store mocking.
GameConfig.Debug = {
	LogLevel = "info",
	-- Use in-memory data instead of DataStores when running in Studio
	-- without API access.
	MockDataInStudio = true,
	-- Deploy each player's active vehicle at the headquarters spawn as soon
	-- as their profile and character are ready. The main menu's Patrol
	-- button deploys through RequestDeploy instead, so this follows SkipMenu
	-- (set below).
	AutoDeploy = true,
	-- Skip the client main menu (quick test builds): no menu on join and the
	-- server auto-deploys as before. The pause menu still works.
	SkipMenu = false,
}
GameConfig.Debug.AutoDeploy = GameConfig.Debug.SkipMenu

-- Studio-only overrides, read from Workspace attributes (ignored in live
-- servers): DebugClock (number, 0..24) pins the time of day on server and
-- clients, street lights and windows included; DebugWeather (string, one of
-- WorldConfig.Weather.states) pins the weather, "rain" fully wet at once.
-- Remove the attribute to hand control back to the normal cycle.
-- DebugFreeCamera (boolean) stops the driving camera from writing
-- CurrentCamera, so a capture tool can place it anywhere while seated.
GameConfig.DebugAttributes = {
	Clock = "DebugClock",
	Weather = "DebugWeather",
	FreeCamera = "DebugFreeCamera",
}

-- Set by the server on ReplicatedStorage (string) when a service failed to
-- load, Init or Start; the main menu shows it instead of waiting forever.
GameConfig.BootErrorAttribute = "BootError"

-- Workspace attributes the server sets while it builds the city; the loading
-- screen (src/first) shows the first and waits for the second.
GameConfig.WorldAttributes = {
	Progress = "WorldProgress", -- 0..1
	Ready = "WorldReady", -- boolean
}

return GameConfig
