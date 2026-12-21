--!strict
--[[
	Spring — closed-form damped spring. Because it uses the analytic solution
	it is unconditionally stable and behaves identically at 20 FPS and 240 FPS,
	which is why camera and UI smoothing use it instead of per-frame lerps.

	Works with any value type supporting + - and scalar * (number, Vector3,
	Vector2).

		local fov = Spring.new(70, 3, 1)   -- value, frequency (Hz), damping ratio
		fov.Target = 85
		camera.FieldOfView = fov:Step(dt)
]]

local Spring = {}
Spring.__index = Spring

export type Spring<T> = {
	Value: T,
	Velocity: T,
	Target: T,
	Frequency: number,
	Damping: number,
	Step: (self: Spring<T>, dt: number) -> T,
	Snap: (self: Spring<T>, value: T) -> (),
	Impulse: (self: Spring<T>, velocity: T) -> (),
}

function Spring.new(initial: any, frequencyHz: number?, dampingRatio: number?): any
	return setmetatable({
		Value = initial,
		Velocity = initial * 0,
		Target = initial,
		Frequency = frequencyHz or 4,
		Damping = dampingRatio or 1,
	}, Spring)
end

function Spring.Step(self: any, dt: number): any
	local damping = self.Damping
	local omega = self.Frequency * 2 * math.pi
	local target = self.Target
	local offset = self.Value - target
	local velocity = self.Velocity

	if dt <= 0 or omega <= 0 then
		return self.Value
	end

	local position
	if damping == 1 then
		local decay = math.exp(-omega * dt)
		position = (offset * (1 + omega * dt) + velocity * dt) * decay + target
		velocity = (velocity * (1 - omega * dt) - offset * (omega * omega * dt)) * decay
	elseif damping < 1 then
		local c = math.sqrt(1 - damping * damping)
		local i = math.cos(omega * c * dt)
		local j = math.sin(omega * c * dt)
		local decay = math.exp(-damping * omega * dt)
		position = (offset * (i + damping * j / c) + velocity * (j / (omega * c))) * decay + target
		velocity = (velocity * (i - damping * j / c) - offset * (j * omega / c)) * decay
	else
		local c = math.sqrt(damping * damping - 1)
		local r1 = -omega * (damping - c)
		local r2 = -omega * (damping + c)
		local co2 = (velocity - offset * r1) * (1 / (r2 - r1))
		local co1 = offset - co2
		local e1 = co1 * math.exp(r1 * dt)
		local e2 = co2 * math.exp(r2 * dt)
		position = e1 + e2 + target
		velocity = e1 * r1 + e2 * r2
	end

	self.Value = position
	self.Velocity = velocity
	return position
end

function Spring.Snap(self: any, value: any)
	self.Value = value
	self.Target = value
	self.Velocity = value * 0
end

function Spring.Impulse(self: any, velocity: any)
	self.Velocity = self.Velocity + velocity
end

return Spring
