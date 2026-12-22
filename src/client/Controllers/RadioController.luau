--!strict
--[[
	RadioController — the police radio's sound.

	For every DispatchLine (DispatchController.Line):
	  1. squelch open, and for priority 3 / tone "alert" the alert tone first;
	  2. a short static bed under the transmission;
	  3. dispatcher lines are spoken with AudioTextToSpeech through a radio
	     chain (Bandpass AudioFilter -> light AudioDistortion -> radio bus);
	  4. a squelch-tail chirp when the line ends. While the radio talks the
	     "radio" duck of Config/AudioMix is on (engine, effects, sirens and
	     music step back).

	Voice rules
	  * only `speaker == "dispatch"` lines are voiced: the player's own "YOU"
	    lines get the push-to-talk click, never a voice (no player text is
	    ever spoken; lines are server-composed from the lexicon);
	  * AutoLocalize = false (English radio phrasing and call signs stay);
	  * VoiceId (a string) and Speed from the line's dispatcher personality
	    (Config/DispatchLexicon), falling back to the `dispatcher` setting;
	  * rate limits: identical lines reuse a cached, already generated
	    instance; new generations spend from a client token bucket
	    (GENERATIONS_PER_MINUTE, BURST) and at most 4 per second. When the
	    budget is exhausted the line is shown as a subtitle only;
	  * nothing is voiced when the radio bus is muted, or for lines over the
	    300-character limit.

	One transmission at a time; a short local queue (MAX_QUEUE) drops the
	oldest when lines pile up. Timing runs in step(dt) — no yielding loops.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DispatchLexicon = require(Shared.Config.DispatchLexicon)
local RadioQueue = require(Shared.Dispatch.RadioQueue)
local Types = require(Shared.Types)

local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local ProfileController = require(script.Parent.ProfileController)

local RadioController = { Priority = 72 }

RadioController.GENERATIONS_PER_MINUTE = 6
RadioController.BURST = 3
RadioController.MAX_PER_SECOND = 4
RadioController.CACHE_SIZE = 16
RadioController.MAX_QUEUE = 3
RadioController.MAX_TEXT = 300
RadioController.ALERT_LEAD = 0.75 -- seconds of alert tone before the voice
RadioController.SQUELCH_LEAD = 0.15
RadioController.LOAD_GRACE = 1.5 -- seconds to wait for a generation before giving up
RadioController.ENGINE_DUCK = 0.7 -- unused; the duck amounts live in Config/AudioMix.DUCK.radio

-- Manifest ids; the first available candidate is used.
RadioController.SOUNDS = {
	alert = { "radio_alert", "radio_tone_alert" },
	squelchOpen = { "radio_squelch", "radio_squelch_open" },
	squelchClose = { "radio_chirp", "radio_squelch_close", "radio_ack", "radio_click" },
	ptt = { "radio_click", "radio_ptt" },
	static = { "radio_static", "radio_static_bed" },
}

type Transmission = {
	line: Types.DispatchLine,
	speakAt: number,
	endAt: number,
	voice: AudioTextToSpeech?,
	voiced: boolean,
	started: boolean,
}

type CacheEntry = { instance: AudioTextToSpeech, key: string, loaded: boolean, failed: boolean, usedAt: number }

type Queued = { line: Types.DispatchLine, speech: AudioTextToSpeech? }

local queue: { Queued } = {}
local current: Transmission? = nil
local clock = 0
local tokens = RadioController.BURST
local recent: { number } = {} -- generation start times (per-second throttle)
local cache: { [string]: CacheEntry } = {}
local chainFolder: Folder? = nil
local chainInput: AudioFilter? = nil
local staticHandle: AudioController.LoopHandle? = nil
local stats = { voiced = 0, subtitleOnly = 0, generated = 0, cacheHits = 0, budgetSkips = 0, dropped = 0 }

local function firstAvailable(candidates: { string }): string?
	for _, id in candidates do
		if AudioController.isAvailable(id) then
			return id
		end
	end
	return nil
end

local function playCue(kind: string)
	local id = firstAvailable((RadioController.SOUNDS :: any)[kind])
	if id then
		local handle = AudioController.play2D(id, "radio")
		handle.play()
		local player = handle.player
		if player then
			player.Ended:Once(handle.destroy)
		end
	end
end

local function voiceFor(line: Types.DispatchLine): DispatchLexicon.Voice
	local wanted = if line.voice ~= "" then line.voice else ProfileController.getSetting("dispatcher")
	local fallback: DispatchLexicon.Voice = DispatchLexicon.voices[1]
	for _, voice in DispatchLexicon.voices do
		if voice.id == wanted then
			return voice
		end
		if voice.id == DispatchLexicon.defaultVoice then
			fallback = voice
		end
	end
	return fallback
end

-- The radio effect chain (built once): Bandpass -> Distortion -> radio bus.
local function chain(): AudioFilter?
	local input = chainInput
	if input and input.Parent then
		return input
	end
	local bus = AudioController.busInput("radio")
	if not bus then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "RadioChain"
	local filter = Instance.new("AudioFilter")
	filter.Name = "Bandpass"
	filter.FilterType = Enum.AudioFilterType.Bandpass
	filter.Frequency = 1700
	filter.Q = 0.9
	filter.Parent = folder
	local distortion = Instance.new("AudioDistortion")
	distortion.Name = "Grit"
	distortion.Level = 0.18
	distortion.Parent = folder
	local w1 = Instance.new("Wire")
	w1.SourceInstance = filter
	w1.TargetInstance = distortion
	w1.Parent = folder
	local w2 = Instance.new("Wire")
	w2.SourceInstance = distortion
	w2.TargetInstance = bus
	w2.Parent = folder
	folder.Parent = bus.Parent or SoundService
	chainFolder = folder
	chainInput = filter
	return filter
end

local function voiceAllowed(): boolean
	return AudioController.getBusVolume("radio") > 0 and AudioController.getBusVolume("master") > 0
end

local function refill(dt: number)
	tokens = math.min(RadioController.BURST, tokens + dt * RadioController.GENERATIONS_PER_MINUTE / 60)
	while recent[1] and clock - recent[1] >= 1 do
		table.remove(recent, 1)
	end
end

local function evictOldest()
	local count, oldestKey, oldestAt = 0, nil :: string?, math.huge
	local playing = current
	local busyVoice = if playing then playing.voice else nil
	for key, entry in cache do
		count += 1
		if entry.usedAt < oldestAt and entry.instance ~= busyVoice then
			oldestKey, oldestAt = key, entry.usedAt
		end
	end
	if count >= RadioController.CACHE_SIZE and oldestKey then
		cache[oldestKey].instance:Destroy()
		cache[oldestKey] = nil
	end
end

-- Returns a (possibly still loading) speech instance for the line, or nil
-- when the line must not or cannot be voiced.
local function speechFor(line: Types.DispatchLine): AudioTextToSpeech?
	if line.speaker ~= "dispatch" or #line.text == 0 or #line.text > RadioController.MAX_TEXT or not voiceAllowed() then
		return nil
	end
	local voice = voiceFor(line)
	local key = voice.ttsVoice .. "|" .. line.text
	local cached = cache[key]
	if cached and not cached.failed then
		cached.usedAt = clock
		stats.cacheHits += 1
		return cached.instance
	end
	if tokens < 1 or #recent >= RadioController.MAX_PER_SECOND then
		stats.budgetSkips += 1
		return nil
	end
	local input = chain()
	if not input then
		return nil
	end
	tokens -= 1
	table.insert(recent, clock)
	evictOldest()
	local speech = Instance.new("AudioTextToSpeech")
	speech.Name = "Speech"
	speech.AutoLocalize = false
	speech.VoiceId = voice.ttsVoice
	speech.Speed = math.clamp(voice.speed, 0.5, 2)
	speech.Volume = 1.6
	speech.Text = line.text
	speech.Parent = chainFolder
	local w = Instance.new("Wire")
	w.SourceInstance = speech
	w.TargetInstance = input
	w.Parent = speech
	local entry: CacheEntry = { instance = speech, key = key, loaded = false, failed = false, usedAt = clock }
	cache[key] = entry
	stats.generated += 1
	task.spawn(function()
		local ok, status = pcall(function(): Enum.AssetFetchStatus
			return speech:LoadAsync()
		end)
		if ok and status == Enum.AssetFetchStatus.Success then
			entry.loaded = true
		else
			entry.failed = true
		end
	end)
	return speech
end

local function entryFor(speech: AudioTextToSpeech?): CacheEntry?
	if not speech then
		return nil
	end
	for _, entry in cache do
		if entry.instance == speech then
			return entry
		end
	end
	return nil
end

local function speechLength(speech: AudioTextToSpeech, text: string, speed: number): number
	local ok, length = pcall(function(): number
		return speech.TimeLength
	end)
	if ok and type(length) == "number" and length > 0 then
		return length
	end
	return RadioQueue.estimateDuration(text) / math.max(speed, 0.5)
end

local function begin(item: Queued)
	local line = item.line
	local alert = line.priority >= 3 or line.tone == "alert"
	local lead = if alert then RadioController.ALERT_LEAD else RadioController.SQUELCH_LEAD
	if line.speaker == "unit" then
		playCue("ptt")
	else
		playCue("squelchOpen")
		if alert then
			playCue("alert")
		end
	end
	local speech = item.speech
	current = {
		line = line,
		speakAt = clock + lead,
		endAt = clock + lead + RadioQueue.estimateDuration(line.text),
		voice = speech,
		voiced = false,
		started = false,
	}
	local static = staticHandle
	if not static then
		local id = firstAvailable(RadioController.SOUNDS.static)
		if id then
			static = AudioController.play2D(id, "radio")
			staticHandle = static
		end
	end
	if static then
		static.setVolume(0.25)
		static.play()
	end
	AudioController.setDuck("radio", true)
end

local function finish()
	local transmission = current
	current = nil
	if transmission and transmission.line.speaker ~= "unit" then
		playCue("squelchClose")
	end
	local static = staticHandle
	if static then
		static.stop()
	end
	if #queue == 0 then
		AudioController.setDuck("radio", false)
	end
end

-- Queues a radio line for sound (the DispatchController.Line handler).
function RadioController.onLine(line: Types.DispatchLine)
	if line.speaker == "system" then
		return
	end
	-- generate (or fetch) the speech now so it is ready when the line's turn comes
	table.insert(queue, { line = line, speech = speechFor(line) })
	while #queue > RadioController.MAX_QUEUE do
		table.remove(queue, 1)
		stats.dropped += 1
	end
end

-- Advances the radio by `dt` seconds. Does not yield.
function RadioController.step(dt: number)
	clock += dt
	refill(dt)
	local transmission = current
	if transmission then
		if not transmission.started and clock >= transmission.speakAt then
			local entry = entryFor(transmission.voice)
			if entry and entry.loaded then
				transmission.started = true
				transmission.voiced = true
				local speech = entry.instance
				speech.TimePosition = 0
				speech:Play()
				stats.voiced += 1
				local voice = voiceFor(transmission.line)
				transmission.endAt = clock + speechLength(speech, transmission.line.text, voice.speed)
			elseif entry and not entry.failed and clock < transmission.speakAt + RadioController.LOAD_GRACE then
				-- still generating: hold the channel a moment
				transmission.endAt = math.max(transmission.endAt, clock + 0.1)
			else
				transmission.started = true
				stats.subtitleOnly += 1
			end
		end
		if clock >= transmission.endAt then
			finish()
		end
		return
	end
	local nextLine = table.remove(queue, 1)
	if nextLine then
		begin(nextLine)
	end
end

-- Counters: voiced, subtitleOnly, generated, cacheHits, budgetSkips, dropped.
function RadioController.stats(): { [string]: number }
	return table.clone(stats)
end

-- True while a transmission occupies the channel.
function RadioController.isBusy(): boolean
	return current ~= nil
end

function RadioController.Init(_self: any) end

function RadioController.Start(_self: any)
	DispatchController.Line:Connect(RadioController.onLine)
	RunService.Heartbeat:Connect(RadioController.step)
end

return RadioController
