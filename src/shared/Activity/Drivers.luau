--!strict
--[[
	Drivers — the contract between ActivityService and a mode, and the list
	of built-in mode drivers.

	A driver is thin glue: it reads server facts through `Deps` (poses, radar
	locks, incidents — functions ActivityService injects, so a spec can pass
	fakes), feeds them to the mode's pure machine and ends the run with
	`deps.complete(player, outcome)`. It never pays, never submits to a board
	and never talks to the client; ActivityService does all of that.

		begin(player, run, deps) -> ok, errorCode     set up run.machine / checkpoints; does not yield
		tick(player, run, dt, now, event, deps)       TickRate Hz; event = "go" | "expired" | nil
		stop(player, run, reason, deps)               every end (finish, leave, disconnect): clean up
		checkpoint(player, run, index, deps)?         ActivityCheckpoint hint from the client
		incidentClosed(player, run, id, outcome, deps)?  IncidentService.Closed for a participant
		countdown: number?                            seconds before GO (default Activities.CountdownSeconds)
]]

local ActivityCore = require(script.Parent.ActivityCore)
local Types = require(script.Parent.Parent.Types)

export type Deps = {
	now: () -> number,
	graph: () -> any,
	getPose: (player: Player) -> (CFrame?, Vector3?),
	getEmergency: (player: Player) -> (number, string),
	getTopSpeed: (player: Player) -> number,
	getLock: (player: Player) -> any,
	getActiveIncident: (player: Player) -> Types.IncidentPublic?,
	getIncidentRecord: (id: number) -> any,
	createScripted: (params: any) -> number?,
	complete: (player: Player, outcome: ActivityCore.Outcome) -> (),
}

export type Driver = {
	begin: (player: Player, run: ActivityCore.Run, deps: Deps) -> (boolean, string?),
	tick: (player: Player, run: ActivityCore.Run, dt: number, now: number, event: string?, deps: Deps) -> (),
	stop: (player: Player, run: ActivityCore.Run, reason: string, deps: Deps) -> (),
	checkpoint: ((player: Player, run: ActivityCore.Run, index: number, deps: Deps) -> ())?,
	incidentClosed: ((player: Player, run: ActivityCore.Run, id: number, outcome: Types.IncidentOutcome, deps: Deps) -> ())?,
	countdown: number?,
}

local Drivers = {}

-- Mode id -> driver for every mode ActivityService runs itself.
function Drivers.builtins(): { [string]: Driver }
	return {}
end

return Drivers
