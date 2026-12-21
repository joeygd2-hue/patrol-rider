--!strict
--[[
	Log — tagged, leveled logging.

		local log = Log.scope("Traffic")
		log.info("spawned %d cars", n)
		log.warn("lane %s has no successor", id)

	Level is global (Log.setLevel). Debug output is off by default so
	production servers stay quiet.
]]

local Log = {}

export type Level = "debug" | "info" | "warn" | "error"
export type Logger = {
	debug: (fmt: string, ...any) -> (),
	info: (fmt: string, ...any) -> (),
	warn: (fmt: string, ...any) -> (),
	error: (fmt: string, ...any) -> (),
}

local ORDER: { [Level]: number } = { debug = 1, info = 2, warn = 3, error = 4 }
local currentLevel = ORDER.info

function Log.setLevel(level: Level)
	currentLevel = ORDER[level]
end

local function format(fmt: string, ...: any): string
	if select("#", ...) == 0 then
		return fmt
	end
	local ok, result = pcall(string.format, fmt, ...)
	if ok then
		return result
	end
	return fmt
end

function Log.scope(tag: string): Logger
	local prefix = "[" .. tag .. "] "
	return {
		debug = function(fmt: string, ...: any)
			if currentLevel <= ORDER.debug then
				print(prefix .. format(fmt, ...))
			end
		end,
		info = function(fmt: string, ...: any)
			if currentLevel <= ORDER.info then
				print(prefix .. format(fmt, ...))
			end
		end,
		warn = function(fmt: string, ...: any)
			if currentLevel <= ORDER.warn then
				warn(prefix .. format(fmt, ...))
			end
		end,
		error = function(fmt: string, ...: any)
			-- Logged as a warning with a traceback rather than thrown: callers
			-- decide whether to abort.
			warn(prefix .. "ERROR: " .. format(fmt, ...) .. "\n" .. debug.traceback())
		end,
	}
end

return Log
