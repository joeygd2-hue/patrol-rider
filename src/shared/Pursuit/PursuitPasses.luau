--!strict
--[[
	PursuitPasses — detects clean close passes of civilian cars (the
	Precision combo, GAME_DESIGN §2.3). Pure geometry over positions the
	server observed; the client is never asked whether it passed anything.

		local tracker = PursuitPasses.new(PursuitConfig.Precision)
		tracker:update(officerId, now, cframe, velocity, cars)   -- every tick
		for _, pass in tracker:settle(now) do ... end            -- now payable
		tracker:cancel(officerId)                                -- on a contact

	A pass is a civilian car that was ahead of the officer and is now behind,
	crossed with a small sideways gap while the officer was fast and actually
	overtaking. It becomes payable `settleSeconds` later unless a contact
	cancels it, so clipping the car you squeezed past pays nothing.
]]

export type Car = { id: number, position: Vector3, velocity: Vector3 }
export type Pass = { officer: number, car: number, kind: "close" | "precision", gap: number }

export type Settings = {
	minSpeed: number,
	minRelativeSpeed: number,
	closeLateral: number,
	precisionLateral: number,
	contactLateral: number,
	settleSeconds: number,
}

type Pending = { pass: Pass, due: number }

export type Tracker = {
	update: (self: Tracker, officerId: number, now: number, cframe: CFrame, velocity: Vector3, cars: { Car }) -> (),
	settle: (self: Tracker, now: number) -> { Pass },
	cancel: (self: Tracker, officerId: number) -> (),
	forget: (self: Tracker, officerId: number) -> (),
}

local REPEAT_SECONDS = 12 -- the same car pays the same officer at most this often

local PursuitPasses = {}
PursuitPasses.__index = PursuitPasses

function PursuitPasses.new(settings: Settings): Tracker
	local self = setmetatable({
		_settings = settings,
		_ahead = {} :: { [number]: { [number]: number } }, -- officer -> car -> last "ahead" distance
		_paid = {} :: { [number]: { [number]: number } }, -- officer -> car -> time of the last pass
		_pending = {} :: { Pending },
	}, PursuitPasses)
	return (self :: any) :: Tracker
end

-- Feeds one officer's pose and the civilian cars around them.
function PursuitPasses.update(
	self: any,
	officerId: number,
	now: number,
	cframe: CFrame,
	velocity: Vector3,
	cars: { Car }
)
	local settings: Settings = self._settings
	local look = cframe.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-4 then
		return
	end
	local forward = flat.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local origin = cframe.Position
	local speed = velocity:Dot(forward)

	local previous: { [number]: number } = self._ahead[officerId] or {}
	local current: { [number]: number } = {}
	local paid: { [number]: number } = self._paid[officerId]
	if not paid then
		paid = {}
		self._paid[officerId] = paid
	end

	for _, car in cars do
		local offset = car.position - origin
		local ahead = offset:Dot(forward)
		current[car.id] = ahead
		local before = previous[car.id]
		if before ~= nil and before > 0 and ahead <= 0 then
			local side = math.abs(offset:Dot(right))
			local closing = speed - car.velocity:Dot(forward)
			local last = paid[car.id]
			if
				speed >= settings.minSpeed
				and closing >= settings.minRelativeSpeed
				and side > settings.contactLateral
				and side <= settings.closeLateral
				and (last == nil or now - last >= REPEAT_SECONDS)
			then
				paid[car.id] = now
				local kind: "close" | "precision" = if side <= settings.precisionLateral then "precision" else "close"
				table.insert(self._pending, {
					pass = { officer = officerId, car = car.id, kind = kind, gap = side },
					due = now + settings.settleSeconds,
				})
			end
		end
	end
	self._ahead[officerId] = current

	for carId, time in paid do
		if now - time > REPEAT_SECONDS * 2 then
			(paid :: { [number]: number? })[carId] = nil
		end
	end
end

-- Returns (and removes) the passes whose settle time has come.
function PursuitPasses.settle(self: any, now: number): { Pass }
	local pending: { Pending } = self._pending
	local ready: { Pass } = {}
	for index = #pending, 1, -1 do
		if now >= pending[index].due then
			table.insert(ready, 1, pending[index].pass)
			table.remove(pending, index)
		end
	end
	return ready
end

-- Drops the officer's passes that have not settled yet (they hit something).
function PursuitPasses.cancel(self: any, officerId: number)
	local pending: { Pending } = self._pending
	for index = #pending, 1, -1 do
		if pending[index].pass.officer == officerId then
			table.remove(pending, index)
		end
	end
end

-- Forgets everything about an officer (left the pursuit).
function PursuitPasses.forget(self: any, officerId: number)
	self._ahead[officerId] = nil
	self._paid[officerId] = nil
	PursuitPasses.cancel(self, officerId)
end

return PursuitPasses
