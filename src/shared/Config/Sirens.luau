--!strict
--[[
	Sirens — siren sets (Customization `siren` items) and horns (`horn`
	items) mapped to Config/AudioManifest sound ids.

	Every set covers every tone in GameConfig.SirenTones. A tone plays one
	looping sound at a PlaybackSpeed (`speed`, 1 = as recorded); a set may add
	a `layer` loop played underneath at Code 3 (the Rumbler). The air horn
	interrupts and ducks the siren (GAME_DESIGN §9).
]]

local GameConfig = require(script.Parent.GameConfig)

export type ToneSound = { sound: string, speed: number }
export type SirenSet = {
	id: string,
	name: string,
	tones: { [string]: ToneSound },
	layer: string?, -- extra loop under every tone
	airHorn: string,
}

local Sirens = {}

Sirens.TONES = GameConfig.SirenTones

local function set(id: string, name: string, tones: { [string]: ToneSound }, layer: string?): SirenSet
	return { id = id, name = name, tones = tones, layer = layer, airHorn = "siren_airhorn" }
end

local function t(sound: string, speed: number): ToneSound
	return { sound = sound, speed = speed }
end

Sirens.sets = {
	standard = set("standard", "Standard Electronic", {
		wail = t("siren_wail", 1),
		yelp = t("siren_yelp", 1),
		phaser = t("siren_phaser", 1),
		hilo = t("siren_hilo", 1),
	}),
	highway = set("highway", "Highway Interceptor", {
		wail = t("siren_wail", 0.93),
		yelp = t("siren_yelp", 0.92),
		phaser = t("siren_phaser", 0.95),
		hilo = t("siren_hilo", 0.94),
	}),
	priority = set("priority", "Priority Pierce", {
		wail = t("siren_wail", 1.08),
		yelp = t("siren_yelp", 1.1),
		phaser = t("siren_phaser", 1.12),
		hilo = t("siren_hilo", 1.06),
	}),
	mechanical = set("mechanical", "Mechanical Growl", {
		wail = t("siren_mechanical", 1),
		yelp = t("siren_mechanical", 2.4),
		phaser = t("siren_phaser", 0.85),
		hilo = t("siren_hilo", 0.85),
	}),
	rumbler = set("rumbler", "Rumbler", {
		wail = t("siren_wail", 1),
		yelp = t("siren_yelp", 1),
		phaser = t("siren_phaser", 1),
		hilo = t("siren_hilo", 1),
	}, "siren_rumbler"),
	twotone = set("twotone", "Continental Two-Tone", {
		wail = t("siren_hilo", 0.9),
		yelp = t("siren_hilo", 1.35),
		phaser = t("siren_hilo", 1.7),
		hilo = t("siren_hilo", 1.0),
	}),
} :: { [string]: SirenSet }

Sirens.DEFAULT_SET = "standard"

-- Horn item visual id -> AudioManifest sound.
Sirens.horns = {
	standard = "horn_standard",
	dual = "horn_dual",
	deep = "horn_deep",
	air = "siren_airhorn", -- same sound as the siren sets' air horn (one upload)
	short = "horn_short",
} :: { [string]: string }

-- The loop (sound id, playback speed) and optional layer for a set and
-- tone; nil sound for "off". Unknown sets fall back to the default. Pure.
function Sirens.soundFor(setId: string?, tone: string): (string?, number, string?)
	if tone == "off" then
		return nil, 1, nil
	end
	local s = (setId and Sirens.sets[setId]) or Sirens.sets[Sirens.DEFAULT_SET]
	local entry = s.tones[tone] or s.tones.wail
	return entry.sound, entry.speed, s.layer
end

-- The air-horn sound of a set.
function Sirens.airHornFor(setId: string?): string
	local s = (setId and Sirens.sets[setId]) or Sirens.sets[Sirens.DEFAULT_SET]
	return s.airHorn
end

-- The horn sound for a HornSound attribute value (default horn when unknown).
function Sirens.hornSound(hornId: string?): string
	return (hornId and Sirens.horns[hornId]) or Sirens.horns.standard
end

return Sirens
