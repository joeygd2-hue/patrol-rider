--!strict
--[[
	Players — AudioPlayer creation and the LoopHandle wrapper shared by
	AudioController and its helpers. Pure instance plumbing; no services.
]]

local Players = {}

export type LoopHandle = {
	setVolume: (volume: number) -> (),
	setPitch: (pitch: number) -> (),
	play: () -> (),
	stop: () -> (),
	destroy: () -> (),
	isPlaying: () -> boolean,
	isNull: boolean,
	player: AudioPlayer?,
}

-- Counters for tests and the report: instances created, skipped ids, plays.
Players.stats = { created = 0, skipped = 0, plays = 0 }
local stats = Players.stats

-- A content id for a manifest / registry asset value, or nil when it is not uploaded.
function Players.contentFor(asset: any): string?
	if type(asset) == "number" then
		if asset <= 0 or asset ~= asset then
			return nil
		end
		return "rbxassetid://" .. tostring(math.floor(asset))
	elseif type(asset) == "string" then
		if asset == "" or asset == "0" or asset == "rbxassetid://0" then
			return nil
		end
		if string.match(asset, "^%d+$") then
			return "rbxassetid://" .. asset
		end
		return asset
	end
	return nil
end

-- A Wire from `source` to `target`, parented to `parent`.
function Players.wire(source: Instance, target: Instance, parent: Instance): Wire
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = parent
	return w
end

-- The handle of a sound that is not uploaded: every call does nothing.
Players.NULL_HANDLE = {
	setVolume = function() end,
	setPitch = function() end,
	play = function() end,
	stop = function() end,
	destroy = function() end,
	isPlaying = function()
		return false
	end,
	isNull = true,
	player = nil,
} :: LoopHandle

-- A new (unparented) AudioPlayer for `content`.
function Players.newPlayer(content: string, baseVolume: number?, looping: boolean): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = content
	player.Looping = looping
	player.Volume = baseVolume or 1
	player.AutoLoad = true
	stats.created += 1
	return player
end

-- A handle over one AudioPlayer whose volume is `base x setVolume`.
function Players.handleFor(player: AudioPlayer, looping: boolean, cleanup: { Instance }): LoopHandle
	local base = player.Volume
	local playing = false
	local destroyed = false
	return {
		setVolume = function(volume: number)
			if not destroyed then
				player.Volume = math.clamp(volume, 0, 10) * base
			end
		end,
		setPitch = function(pitch: number)
			if not destroyed then
				player.PlaybackSpeed = math.clamp(pitch, 0.05, 20)
			end
		end,
		play = function()
			if destroyed or (playing and looping) then
				return
			end
			playing = true
			if not looping then
				player.TimePosition = 0
			end
			player:Play()
			stats.plays += 1
		end,
		stop = function()
			if playing and not destroyed then
				playing = false
				player:Stop()
			end
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			playing = false
			for index = #cleanup, 1, -1 do
				cleanup[index]:Destroy()
			end
		end,
		isPlaying = function()
			return playing
		end,
		isNull = false,
		player = player,
	}
end

return Players
