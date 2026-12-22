--!strict
--[[
	AudioMath — pure helpers for the audio runtime (no instances, no services):
	decibels, cross-fades in log-rpm space, speed curves, Doppler, distance
	low-pass and the reverb-zone classifier. Everything here is unit-tested
	offline (tests/specs/audio).
]]

local AudioMath = {}

-- Linear gain for a level in dB.
function AudioMath.dbToGain(db: number): number
	return 10 ^ (db / 20)
end

-- Level in dB for a linear gain (-math.huge for 0).
function AudioMath.gainToDb(gain: number): number
	if gain <= 0 then
		return -math.huge
	end
	return 20 * math.log10(gain)
end

-- Smoothstep of t clamped to 0..1.
function AudioMath.smooth01(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Exponential approach factor for a time constant `tau` seconds over `dt`.
function AudioMath.approach(tau: number, dt: number): number
	if tau <= 0 then
		return 1
	end
	return 1 - math.exp(-dt / tau)
end

--[[
	Band weights for loops recorded at ascending reference rpms `refs`: each
	band owns the rpm range around its reference; neighbours hand over around
	the geometric mean of their references over `octaves` (in log2 rpm).
	Weights sum to 1 (amplitude: take the square root for equal power).
	Writes into `out` (reused, no allocation) and returns it.
]]
function AudioMath.bandWeights(refs: { number }, rpm: number, octaves: number, out: { number }): { number }
	local count = #refs
	for index = 1, count do
		out[index] = 0
	end
	for index = count + 1, #out do
		out[index] = nil
	end
	if count == 0 then
		return out
	end
	local u = math.log(math.max(rpm, 1), 2)
	local width = math.max(octaves, 1e-3)
	local remaining = 1
	for index = 1, count - 1 do
		local boundary = 0.5 * (math.log(math.max(refs[index], 1), 2) + math.log(math.max(refs[index + 1], 1), 2))
		local above = AudioMath.smooth01((u - boundary) / width + 0.5)
		out[index] = remaining * (1 - above)
		remaining *= above
	end
	out[count] = remaining
	return out
end

-- Loudness-style curve of a speed (studs/s): (speed / ref)^exponent, clamped to 0..max.
function AudioMath.speedCurve(speed: number, ref: number, exponent: number, max: number?): number
	local share = math.abs(speed) / math.max(ref, 1e-3)
	return math.clamp(share ^ exponent, 0, max or 1)
end

-- Linear interpolation.
function AudioMath.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

--[[
	Doppler pitch factor for a source heard by a listener (positions in studs,
	velocities in studs/s). `scale` exaggerates (1 = physical), the result is
	clamped to [lo, hi]. Speed of sound c in studs/s (343 m/s = 1225 studs/s).
]]
function AudioMath.doppler(
	listener: Vector3,
	listenerVelocity: Vector3,
	source: Vector3,
	sourceVelocity: Vector3,
	c: number,
	scale: number,
	lo: number,
	hi: number
): number
	local offset = source - listener
	local distance = offset.Magnitude
	if distance < 1e-3 then
		return 1
	end
	local towardSource = offset / distance
	-- positive when the listener moves toward the source / the source toward the listener
	local vListener = listenerVelocity:Dot(towardSource) * scale
	local vSource = -sourceVelocity:Dot(towardSource) * scale
	local limit = c * 0.9
	vListener = math.clamp(vListener, -limit, limit)
	vSource = math.clamp(vSource, -limit, limit)
	return math.clamp((c + vListener) / (c - vSource), lo, hi)
end

-- Air absorption: a low-pass cut-off (Hz) that falls from nearHz to farHz
-- between `near` and `far` studs (log-frequency interpolation).
function AudioMath.distanceLowpass(distance: number, near: number, far: number, nearHz: number, farHz: number): number
	local t = math.clamp((distance - near) / math.max(far - near, 1), 0, 1)
	return math.exp(math.log(nearHz) + (math.log(farHz) - math.log(nearHz)) * t)
end

--[[
	Reverb zone from three probe rays cast from the listener: up, left and
	right (hit distance in studs, or nil when nothing was hit; `taggedPreset`
	is the ReverbPreset of a tagged zone part when one was hit or contains
	the listener). Rules:
	  * a tagged preset wins;
	  * covered (up hit within `upMax`) and walled on both sides within
	    `sideMax` -> "tunnel";
	  * covered only -> "underpass";
	  * otherwise "open".
]]
function AudioMath.classifyZone(
	up: number?,
	left: number?,
	right: number?,
	taggedPreset: string?,
	upMax: number,
	sideMax: number
): string
	if taggedPreset and taggedPreset ~= "" then
		return taggedPreset
	end
	local covered = up ~= nil and up <= upMax
	if not covered then
		return "open"
	end
	if left ~= nil and right ~= nil and left <= sideMax and right <= sideMax then
		return "tunnel"
	end
	return "underpass"
end

return AudioMath
