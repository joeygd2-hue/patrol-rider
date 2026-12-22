--!strict
--[[
	TurnSignal — the turn signals of a player car, as pure functions.

	The server keeps the mode in the car's `TurnSignal` attribute (SetTurnSignal),
	every client blinks the lamps from it (EmergencyLightsController), and the
	arrows on the dash follow the lamps. TurnSignalController reads the keys,
	plays the relay and switches the signal off after the corner.
]]

local TurnSignal = {}

export type Mode = "off" | "left" | "right" | "hazard"
export type Cancel = { armed: boolean, centred: number }

TurnSignal.MODES = { "off", "left", "right", "hazard" }
TurnSignal.PERIOD = 0.7 -- seconds per flash: 86 a minute (law: 60 to 120)
-- Self-cancelling: once the wheel was turned past ARM toward the signal and
-- then stayed within CENTRE for HOLD seconds.
TurnSignal.ARM = 0.35
TurnSignal.CENTRE = 0.12
TurnSignal.HOLD = 0.9

function TurnSignal.isMode(value: any): boolean
	return type(value) == "string" and table.find(TurnSignal.MODES, value) ~= nil
end

-- The mode after pressing `button` ("left" | "right" | "hazard"): the same
-- button again switches off.
function TurnSignal.press(mode: string, button: string): string
	return if mode == button then "off" else button
end

-- Are the left and right lamps lit `elapsed` seconds after switching on?
-- The first flash starts at once.
function TurnSignal.lit(mode: string?, elapsed: number): (boolean, boolean)
	if mode == nil or mode == "off" then
		return false, false
	end
	local on = elapsed % TurnSignal.PERIOD < TurnSignal.PERIOD / 2
	return on and (mode == "left" or mode == "hazard"), on and (mode == "right" or mode == "hazard")
end

function TurnSignal.newCancel(): Cancel
	return { armed = false, centred = 0 }
end

-- Feeds the steering (-1 left .. 1 right); true when the signal has done its
-- job. Hazard lights never cancel.
function TurnSignal.cancels(state: Cancel, mode: string, steer: number, dt: number): boolean
	if mode ~= "left" and mode ~= "right" then
		state.armed, state.centred = false, 0
		return false
	end
	local toward = if mode == "left" then -steer else steer
	if toward > TurnSignal.ARM then
		state.armed = true
	end
	state.centred = if math.abs(steer) < TurnSignal.CENTRE then state.centred + dt else 0
	if state.armed and state.centred >= TurnSignal.HOLD then
		state.armed, state.centred = false, 0
		return true
	end
	return false
end

return TurnSignal
