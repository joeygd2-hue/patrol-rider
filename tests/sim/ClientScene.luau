--[[
	ClientScene — a client environment with remotes, the local player's
	character and a vehicle built by VehicleBuilder standing on a y = 0
	ground plane (sphere-correct wheel casts). Used by the client vehicle specs.

		local ClientScene = t.load("sim/ClientScene")
		local scene = ClientScene.new(t, { vehicleId = "sentinel", controllers = { "InputController", "VehicleController" } })
		scene:sit()
		scene.env.advance(1 / 60, 10)
]]

local ClientScene = {}
ClientScene.__index = ClientScene

local CONTROLLERS = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"

function ClientScene.new(t: any, options: { [string]: any }?)
	local opts = options or {}
	local env = t.newEnv({ side = "client" })
	local roblox = env.roblox
	local Vector3, Enum = roblox.Vector3, roblox.Enum
	if not opts.shippedMeshes then
		-- the same scene whichever cars already have a mesh pack
		local packs = env.find("ReplicatedStorage/Shared"):FindFirstChild("CarMeshes")
		if packs then
			packs:ClearAllChildren()
		end
	end
	local player = env.addPlayer("Driver", 900)

	-- the server would have created the remotes before the client runs
	local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
	local folder = roblox.Instance.new("Folder")
	folder.Name = "Remotes"
	for name, def in RemoteDefs.defs do
		local className = if def.kind == "Function"
			then "RemoteFunction"
			elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
			else "RemoteEvent"
		local remote = roblox.Instance.new(className)
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = env.game:GetService("ReplicatedStorage")

	if not env.workspace.CurrentCamera then
		local camera = roblox.Instance.new("Camera")
		camera.Parent = env.workspace
		env.workspace.CurrentCamera = camera
	end

	local controllers = {}
	for _, name in opts.controllers or { "InputController", "VehicleController" } do
		local controller = env.require(CONTROLLERS .. name)
		controllers[name] = controller
		if controller.Init then
			controller:Init()
		end
	end
	for _, name in opts.controllers or { "InputController", "VehicleController" } do
		if controllers[name].Start then
			controllers[name]:Start()
		end
	end
	player:LoadCharacter()
	env.flush()

	local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local Builder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
	local def = Catalog.get(opts.vehicleId or "sentinel")
	local model = Builder.build(def, {}, { plate = "TEST" })
	model:SetAttribute(GameConfig.VehicleAttributes.OwnerUserId, opts.ownerId or 900)
	model:SetAttribute(GameConfig.VehicleAttributes.VehicleId, def.id)
	model.Parent = env.workspace
	local root = model.PrimaryPart
	root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
	root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)

	local radius = def.body.wheelRadius
	env.setRaycast(function(origin, direction)
		if direction.Y >= 0 then
			return nil
		end
		local travel = (origin.Y - radius) / -direction.Unit.Y
		if travel < 0 or travel > direction.Magnitude then
			return nil
		end
		return {
			Distance = travel,
			Normal = Vector3.new(0, 1, 0),
			Position = origin + direction.Unit * travel,
			Material = Enum.Material.Asphalt,
			Instance = env.workspace,
		}
	end)

	return setmetatable({
		env = env,
		player = player,
		humanoid = player.Character:FindFirstChild("Humanoid"),
		controllers = controllers,
		GameConfig = GameConfig,
		def = def,
		model = model,
		root = root,
	}, ClientScene)
end

-- Seats the local character in the vehicle's DriveSeat.
function ClientScene:sit()
	self.model:FindFirstChild(self.GameConfig.VehicleParts.Seat):Sit(self.humanoid)
	self.env.flush()
end

return ClientScene
