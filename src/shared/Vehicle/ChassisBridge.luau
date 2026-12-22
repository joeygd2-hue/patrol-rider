--!strict
--[[
	ChassisBridge — the thin layer between Roblox datatypes and the pure
	ChassisSim numbers. Shared by the local VehicleController and any later
	Server-Authority binding. No services, no yields; it only converts.

	  writeBody(body, cframe, velocity, spin, mass, size, gravity)
	      fills a ChassisTypes.BodyState from the chassis part (whose centre is
	      the centre of mass by the VehicleBuilder contract)
	  castLocal(spec, index)   wheel cast origin in chassis space
	  writeContact(contact, result, castLength)   RaycastResult? -> WheelContact
	  surfaceGrip(material)    grip multiplier per surface
	  wheelC0(anchor, offset, steer, spin)        Mount weld C0 for a wheel
	  hubsFromMounts(anchors)  measured wheel anchors -> Geometry hub list
]]

local ChassisTypes = require(script.Parent.ChassisTypes)

type BodyState = ChassisTypes.BodyState
type WheelContact = ChassisTypes.WheelContact

local ChassisBridge = {}

local TAU = 2 * math.pi

-- Grip multipliers by surface (1 = dry asphalt). Unlisted materials use 0.85.
ChassisBridge.SURFACE_GRIP = {
	[Enum.Material.Asphalt] = 1,
	[Enum.Material.Concrete] = 1,
	[Enum.Material.Pavement] = 0.98,
	[Enum.Material.SmoothPlastic] = 0.95,
	[Enum.Material.Plastic] = 0.95,
	[Enum.Material.Brick] = 0.92,
	[Enum.Material.Cobblestone] = 0.88,
	[Enum.Material.Metal] = 0.85,
	[Enum.Material.DiamondPlate] = 0.88,
	[Enum.Material.Wood] = 0.85,
	[Enum.Material.WoodPlanks] = 0.85,
	[Enum.Material.Slate] = 0.9,
	[Enum.Material.Rock] = 0.85,
	[Enum.Material.Basalt] = 0.85,
	[Enum.Material.Ground] = 0.72,
	[Enum.Material.Mud] = 0.55,
	[Enum.Material.Grass] = 0.7,
	[Enum.Material.LeafyGrass] = 0.68,
	[Enum.Material.Sand] = 0.6,
	[Enum.Material.Snow] = 0.45,
	[Enum.Material.Glacier] = 0.3,
	[Enum.Material.Ice] = 0.25,
} :: { [Enum.Material]: number }

-- Surface grip multiplier for a material (1 = dry asphalt).
function ChassisBridge.surfaceGrip(material: Enum.Material): number
	return ChassisBridge.SURFACE_GRIP[material] or 0.85
end

-- Fills `body` from the chassis part's pose and motion. `size` is the chassis
-- part size (studs); inertia is that of a uniform box of `mass`.
function ChassisBridge.writeBody(
	body: BodyState,
	cframe: CFrame,
	velocity: Vector3,
	spin: Vector3,
	mass: number,
	size: Vector3,
	gravity: number
)
	local px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cframe:GetComponents()
	body.px, body.py, body.pz = px, py, pz
	body.r00, body.r01, body.r02 = r00, r01, r02
	body.r10, body.r11, body.r12 = r10, r11, r12
	body.r20, body.r21, body.r22 = r20, r21, r22
	body.vx, body.vy, body.vz = velocity.X, velocity.Y, velocity.Z
	body.wx, body.wy, body.wz = spin.X, spin.Y, spin.Z
	body.mass = mass
	body.gravity = gravity
	local x2, y2, z2 = size.X * size.X, size.Y * size.Y, size.Z * size.Z
	body.inertiaX = mass / 12 * (y2 + z2)
	body.inertiaY = mass / 12 * (x2 + z2)
	body.inertiaZ = mass / 12 * (x2 + y2)
end

-- A BodyState with every field zeroed (mass 1), to be filled by writeBody.
function ChassisBridge.newBody(): BodyState
	return {
		px = 0,
		py = 0,
		pz = 0,
		r00 = 1,
		r01 = 0,
		r02 = 0,
		r10 = 0,
		r11 = 1,
		r12 = 0,
		r20 = 0,
		r21 = 0,
		r22 = 1,
		vx = 0,
		vy = 0,
		vz = 0,
		wx = 0,
		wy = 0,
		wz = 0,
		mass = 1,
		gravity = 196.2,
		inertiaX = 1,
		inertiaY = 1,
		inertiaZ = 1,
	}
end

-- Four empty wheel contacts.
function ChassisBridge.newContacts(): { WheelContact }
	local contacts = {}
	for index = 1, 4 do
		contacts[index] = { hit = false, distance = 0, nx = 0, ny = 1, nz = 0, grip = 1 }
	end
	return contacts
end

-- Wheel cast origin in chassis-part space (studs).
function ChassisBridge.castLocal(spec: ChassisTypes.ChassisSpec, index: number): Vector3
	local g = spec.geometry
	return Vector3.new(g.wheelX[index], g.wheelY[index] + g.castUp, g.wheelZ[index])
end

-- Writes a cast result into a contact. A hit farther than `castLength` or a
-- non-finite distance counts as a miss.
function ChassisBridge.writeContact(contact: WheelContact, result: RaycastResult?, castLength: number)
	if result == nil then
		contact.hit = false
		return
	end
	local distance = result.Distance
	if distance ~= distance or distance > castLength then
		contact.hit = false
		return
	end
	local normal = result.Normal
	contact.hit = true
	contact.distance = distance
	contact.nx, contact.ny, contact.nz = normal.X, normal.Y, normal.Z
	contact.grip = ChassisBridge.surfaceGrip(result.Material)
end

-- Mount weld C0 (chassis space) for a wheel: `anchor` at ride height, moved
-- down by `offset` studs, steered by `steer` radians (positive = right) and
-- rolled by `spin` radians (positive = rolling forward; wheel axle = X).
function ChassisBridge.wheelC0(anchor: Vector3, offset: number, steer: number, spin: number): CFrame
	return CFrame.new(anchor.X, anchor.Y - offset, anchor.Z)
		* CFrame.Angles(0, -steer, 0)
		* CFrame.Angles(-(spin % TAU), 0, 0)
end

-- Hub positions (wheel order FL FR RL RR) relative to the centre of mass, as
-- ChassisSpec.geometryFromHubs expects, from Vector3 anchors.
function ChassisBridge.hubsFromAnchors(anchors: { Vector3 }): { { number } }
	local hubs = {}
	for index = 1, 4 do
		local anchor = anchors[index]
		hubs[index] = { anchor.X, anchor.Y, anchor.Z }
	end
	return hubs
end

-- True when two anchor sets differ by more than `tolerance` studs anywhere.
function ChassisBridge.anchorsDiffer(a: { Vector3 }, b: { Vector3 }, tolerance: number): boolean
	for index = 1, 4 do
		if (a[index] - b[index]).Magnitude > tolerance then
			return true
		end
	end
	return false
end

-- Size of a velocity discontinuity (studs/s): the measured velocity after the
-- physics step against the one the held force and gravity should have given.
function ChassisBridge.impactSpeed(
	before: Vector3,
	after: Vector3,
	force: Vector3,
	mass: number,
	gravity: number,
	dt: number
): number
	local expected = before + (force / mass - Vector3.new(0, gravity, 0)) * dt
	return (after - expected).Magnitude
end

return ChassisBridge
