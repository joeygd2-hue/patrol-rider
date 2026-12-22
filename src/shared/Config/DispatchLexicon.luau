--!strict
--[[
	DispatchLexicon — every phrase the radio can say, per dispatcher
	personality. All wording is original to PATROLRIDER; codes mean what our
	own fiction says they mean:

		Code 2  respond promptly, lights optional, no siren
		Code 3  lights and siren
		Code 4  incident over, no more units needed

	A phrase pool is addressed by a segment key ("opener.radar",
	"incident.speeding", "response.code3", ...). `all` is the shared pool; a
	personality may replace it with its own. Dispatch/DispatchComposer picks
	one variant per segment and returns both the subtitle text and the
	segment ids ("opener.radar.2"), so a voice clip library or text-to-speech
	can be assembled from the same list and never disagree with the subtitle.

	Dynamic segments (not in this table): "num.<digit>", "unit.<word>",
	"char.<letter>", "street:<name>", "district:<name>".
]]

export type Voice = {
	id: string,
	name: string,
	style: string,
	ttsVoice: string, -- AudioTextToSpeech.VoiceId (a string) if speech is generated
	speed: number, -- AudioTextToSpeech.Speed
}

export type Pool = { all: { string }, [string]: { string } }

local DispatchLexicon = {}

DispatchLexicon.defaultVoice = "delta"

-- Dispatcher personalities. "delta" is the default in the profile settings.
DispatchLexicon.voices = {
	{ id = "delta", name = "Dispatcher Delta", style = "Measured and by the book", ttsVoice = "4", speed = 1.05 },
	{ id = "kilo", name = "Dispatcher Kilo", style = "Clipped, no wasted words", ttsVoice = "3", speed = 1.2 },
	{ id = "sierra", name = "Dispatcher Sierra", style = "Warm and conversational", ttsVoice = "6", speed = 1.0 },
} :: { Voice }

-- Unit-type words of Meridian Highway Patrol call signs (sector-word-beat).
DispatchLexicon.unitWords = { "Adam", "Henry", "King", "Mary", "Robert", "Victor" }

local phrases: { [string]: Pool } = {
	-- addressee ---------------------------------------------------------
	["addr.all"] = {
		all = { "All units", "Attention all units" },
		kilo = { "All units", "All cars" },
		sierra = { "All units", "Everybody listening" },
	},
	["addr.near"] = {
		all = { "Any unit near", "Units near" },
		kilo = { "Any car near", "Cars near" },
		sierra = { "Anyone close to", "Any unit around" },
	},

	-- openers -----------------------------------------------------------
	["opener.report"] = {
		all = { "report of", "we have a report of" },
		kilo = { "report:", "reported:" },
		sierra = { "we're getting a report of", "word just came in about" },
	},
	["opener.caller"] = {
		all = { "caller reports", "a caller is reporting" },
		kilo = { "caller says", "caller has" },
		sierra = { "a caller tells us about", "someone just phoned in" },
	},
	["opener.patrol"] = {
		all = { "patrol reports", "a patrol unit reports" },
		kilo = { "patrol has", "unit reports" },
		sierra = { "one of ours is reporting", "a patrol car is calling in" },
	},
	["opener.camera"] = {
		all = { "traffic camera flags", "camera network flags" },
		kilo = { "camera has", "camera flags" },
		sierra = { "the cameras just picked up", "a traffic camera is showing" },
	},
	["opener.plate"] = {
		all = { "plate reader hit:", "plate reader flags" },
		kilo = { "plate hit:", "reader has" },
		sierra = { "the plate reader lit up on", "we have a plate hit on" },
	},
	["opener.radar"] = {
		all = { "radar hit:", "radar flags" },
		kilo = { "radar:", "radar has" },
		sierra = { "radar is showing", "radar just clocked" },
	},

	-- incidents ---------------------------------------------------------
	["incident.speeding"] = {
		all = { "a speeding vehicle", "a vehicle well over the limit" },
		kilo = { "a speeder", "a fast mover" },
		sierra = { "a car in a real hurry", "somebody flying past the limit" },
	},
	["incident.reckless"] = {
		all = { "a reckless driver", "a vehicle weaving through traffic" },
		kilo = { "a reckless driver", "a weaver" },
		sierra = { "a driver cutting people up", "a car slicing through traffic" },
	},
	["incident.impaired"] = {
		all = { "a possible impaired driver", "a vehicle drifting between lanes" },
		kilo = { "a possible impaired driver", "a drifter" },
		sierra = { "a driver who can't hold a lane", "a car wandering all over the road" },
	},
	["incident.wrong_way"] = {
		all = { "a wrong-way driver", "a vehicle travelling against traffic" },
		kilo = { "a wrong-way driver", "a wrong-way vehicle" },
		sierra = { "a driver headed the wrong way", "a car going against the flow" },
	},
	["incident.stolen_vehicle"] = {
		all = { "a stolen vehicle", "a vehicle reported stolen" },
		kilo = { "a stolen vehicle", "a stolen" },
		sierra = { "a car that was reported stolen", "a vehicle that isn't with its owner" },
	},
	["incident.bolo"] = {
		all = { "a lookout vehicle", "a vehicle matching an active lookout" },
		kilo = { "a lookout vehicle", "a lookout match" },
		sierra = { "a car we've been looking for", "a match on the lookout list" },
	},
	["incident.hit_and_run"] = {
		all = { "a hit and run", "a vehicle that left a collision scene" },
		kilo = { "a hit and run", "a vehicle leaving a collision" },
		sierra = { "a driver who hit someone and kept going", "a car that fled a fender-bender" },
	},
	["incident.street_racing"] = {
		all = { "a street race in progress", "vehicles racing" },
		kilo = { "a street race", "racers" },
		sierra = { "a couple of cars racing each other", "a street race getting started" },
	},
	["incident.evading"] = {
		all = { "a vehicle refusing to stop", "a vehicle evading a patrol unit" },
		kilo = { "a vehicle refusing to stop", "a runner" },
		sierra = { "a driver who won't pull over", "a car running from one of ours" },
	},
	["incident.robbery_getaway"] = {
		all = { "a getaway vehicle from a robbery", "a robbery suspect vehicle" },
		kilo = { "a robbery getaway vehicle", "a getaway vehicle" },
		sierra = { "the getaway car from a robbery", "a car leaving a robbery in a hurry" },
	},

	-- vehicle -----------------------------------------------------------
	["color.black"] = { all = { "black" } },
	["color.white"] = { all = { "white" } },
	["color.silver"] = { all = { "silver" } },
	["color.grey"] = { all = { "grey" } },
	["color.gray"] = { all = { "grey" } },
	["color.red"] = { all = { "red" } },
	["color.blue"] = { all = { "blue" } },
	["color.green"] = { all = { "green" } },
	["color.yellow"] = { all = { "yellow" } },
	["color.orange"] = { all = { "orange" } },
	["color.brown"] = { all = { "brown" } },
	["color.tan"] = { all = { "tan" } },
	["color.gold"] = { all = { "gold" } },
	["color.purple"] = { all = { "purple" } },
	["color.dark"] = { all = { "dark" } },
	["class.sedan"] = { all = { "sedan" } },
	["class.coupe"] = { all = { "coupe" } },
	["class.sports car"] = { all = { "sports car" } },
	["class.muscle car"] = { all = { "muscle car" } },
	["class.suv"] = { all = { "SUV" } },
	["class.pickup"] = { all = { "pickup" } },
	["class.van"] = { all = { "van" } },
	["class.truck"] = { all = { "truck" } },
	["class.hatchback"] = { all = { "hatchback" } },
	["class.wagon"] = { all = { "wagon" } },
	["class.compact"] = { all = { "compact" } },
	["class.vehicle"] = { all = { "vehicle" } },
	["vehicle.plate"] = { all = { "plate" } },

	-- location ----------------------------------------------------------
	["dir.northbound"] = { all = { "northbound" } },
	["dir.southbound"] = { all = { "southbound" } },
	["dir.eastbound"] = { all = { "eastbound" } },
	["dir.westbound"] = { all = { "westbound" } },
	["conn.on"] = { all = { "on" } },
	["conn.near"] = { all = { "near" } },
	["conn.at"] = { all = { "at" } },
	["conn.in"] = { all = { "in" } },

	-- speed bands (never raw numbers) -------------------------------------
	["speed.over_80"] = {
		all = { "over eighty" },
		kilo = { "eighty plus" },
		sierra = { "better than eighty" },
	},
	["speed.over_100"] = {
		all = { "over one hundred" },
		kilo = { "hundred plus" },
		sierra = { "better than a hundred" },
	},
	["speed.over_120"] = {
		all = { "over one twenty" },
		kilo = { "one twenty plus" },
		sierra = { "better than one twenty" },
	},
	["speed.over_150"] = {
		all = { "over one fifty" },
		kilo = { "one fifty plus" },
		sierra = { "better than one fifty" },
	},

	-- response and caution ----------------------------------------------
	["response.code2"] = {
		all = { "Respond code two.", "Code two response." },
		kilo = { "Code two.", "Roll code two." },
		sierra = { "Head over code two.", "Take it code two, please." },
	},
	["response.code3"] = {
		all = { "Respond code three.", "Code three response." },
		kilo = { "Code three.", "Roll code three." },
		sierra = { "Get there code three.", "Lights and siren on this one." },
	},
	["response.intercept"] = {
		all = { "Move to intercept.", "Position to intercept." },
		kilo = { "Intercept.", "Go intercept." },
		sierra = { "Go get in behind it.", "See if you can catch up to it." },
	},
	["response.observe"] = {
		all = { "Observe and report.", "Locate, observe and report." },
		kilo = { "Observe. Report.", "Eyes on, report." },
		sierra = { "Keep your eyes open and call it in.", "If you spot it, let us know." },
	},
	["response.confirm_stop"] = {
		all = { "Confirm and initiate a stop.", "Confirm the plate and initiate a stop." },
		kilo = { "Confirm. Stop it.", "Confirm, then stop." },
		sierra = { "Confirm it and light it up.", "Check the plate and pull it over." },
	},
	["response.assist"] = {
		all = { "Units to assist, code three.", "Available units assist, code three." },
		kilo = { "Assist. Code three.", "Units assist, code three." },
		sierra = { "Go help them out, code three.", "They could use a hand, code three." },
	},
	["caution.general"] = {
		all = { "Use caution.", "Proceed with caution." },
		kilo = { "Caution.", "Use caution." },
		sierra = { "Be careful out there.", "Watch yourselves on this one." },
	},
	["caution.traffic"] = {
		all = { "Heavy traffic in the area.", "Traffic is heavy in the area." },
		kilo = { "Heavy traffic.", "Traffic is heavy." },
		sierra = { "It's busy out there, mind the traffic.", "Lots of traffic around, take care." },
	},

	-- pursuit updates ---------------------------------------------------
	["update.pursuit_start"] = {
		all = { "is in pursuit of", "is pursuing" },
		kilo = { "in pursuit of", "pursuing" },
		sierra = { "is chasing", "has a runner:" },
	},
	["update.direction"] = {
		all = { "suspect now", "suspect vehicle now" },
		kilo = { "suspect", "now" },
		sierra = { "your suspect is", "they're now" },
	},
	["update.speeds"] = {
		all = { "speeds", "speeds now" },
		kilo = { "speed", "running" },
		sierra = { "they're doing", "pace is" },
	},
	["update.level2"] = {
		all = { "Pursuit level two.", "Pursuit is now level two." },
		kilo = { "Level two.", "Pursuit level two." },
		sierra = { "This is a level two pursuit now.", "Stepping it up to level two." },
	},
	["update.level3"] = {
		all = { "Pursuit level three.", "Pursuit is now level three." },
		kilo = { "Level three.", "Pursuit level three." },
		sierra = { "We're at level three now.", "Stepping it up to level three." },
	},
	["update.level4"] = {
		all = { "Pursuit level four.", "Pursuit is now level four." },
		kilo = { "Level four.", "Pursuit level four." },
		sierra = { "That makes it level four.", "Stepping it up to level four." },
	},
	["update.level5"] = {
		all = { "Pursuit level five. All available units.", "Pursuit is now level five. All available units." },
		kilo = { "Level five. All units.", "Pursuit level five. All units." },
		sierra = { "Level five. Everyone we have is coming.", "This is level five, sending everybody." },
	},
	["update.ai_unit_enroute"] = {
		all = { "Second unit attaching.", "A second unit is attaching." },
		kilo = { "Second unit attaching.", "Backup rolling." },
		sierra = { "Sending a second unit to you.", "Help is on its way to you." },
	},
	["update.ai_unit"] = {
		all = { "Second unit is with you.", "Second unit has joined." },
		kilo = { "Second unit on you.", "Backup with you." },
		sierra = { "Your second unit is right behind you.", "You've got company now, in a good way." },
	},
	["update.air_enroute"] = {
		all = { "Air unit en route.", "Air support is en route." },
		kilo = { "Air unit rolling.", "Air en route." },
		sierra = { "The air unit is heading your way.", "Getting the air unit up for you." },
	},
	["update.air"] = {
		all = { "Air unit overhead.", "Air unit is overhead." },
		kilo = { "Air overhead.", "Air on station." },
		sierra = { "The air unit is right above you.", "Air unit has arrived overhead." },
	},
	["update.air_hold"] = {
		all = { "Air unit has visual,", "Air unit is holding visual," },
		kilo = { "Air has visual,", "Air holding," },
		sierra = { "The air unit still has eyes on it,", "Air is keeping it in sight," },
	},
	["update.air_reacquire"] = {
		all = { "Air unit has visual again,", "Air unit has reacquired the suspect," },
		kilo = { "Air has it again,", "Air reacquired," },
		sierra = { "The air unit found it again,", "Air picked it back up," },
	},
	["update.roadblock_set"] = {
		all = { "Roadblock set", "Roadblock is set" },
		kilo = { "Roadblock set", "Block set" },
		sierra = { "We have a roadblock ready", "There's a roadblock waiting" },
	},
	["update.roadblock_hit"] = {
		all = { "Suspect slowed at the roadblock.", "Roadblock was effective, suspect slowed." },
		kilo = { "Roadblock worked. Suspect slowing.", "Suspect slowed at the block." },
		sierra = { "The roadblock made them think twice.", "That roadblock took some speed off them." },
	},
	["update.strip_set"] = {
		all = { "Deflation strip going down", "Tyre deflation strip is set" },
		kilo = { "Strip going down", "Strip set" },
		sierra = { "We're laying a deflation strip", "A tyre strip is going down" },
	},
	["update.strip_hit"] = {
		all = { "Strip was effective, suspect is losing speed.", "Suspect crossed the strip and is losing speed." },
		kilo = { "Strip hit. Suspect losing speed.", "Good strip. Suspect slowing." },
		sierra = { "They ran over the strip, they're slowing down.", "The strip did its job, they're losing speed." },
	},
	["update.visual_lost"] = {
		all = { "visual lost. Last seen", "we have lost visual. Last seen" },
		kilo = { "visual lost. Last seen", "lost visual. Last seen" },
		sierra = { "we've lost sight of it. Last seen", "nobody has eyes on it. Last seen" },
	},
	["update.search"] = {
		all = { "Search the area.", "Begin a search of the area." },
		kilo = { "Search.", "Search the area." },
		sierra = { "Have a look around the area.", "Fan out and take a look." },
	},
	["update.visual_regained"] = {
		all = { "visual regained,", "we have visual again," },
		kilo = { "visual regained,", "visual again," },
		sierra = { "we have eyes on it again,", "it's back in sight," },
	},
	["update.first_contact"] = {
		all = { "Good contact. Hold that position.", "You are on the suspect. Hold your position." },
		kilo = { "Good contact. Hold.", "On the suspect. Hold." },
		sierra = { "That's it, stay right there on them.", "Nice work, hold that spot." },
	},
	["update.slowing"] = {
		all = { "Suspect is slowing.", "Suspect is losing speed." },
		kilo = { "Suspect slowing.", "Losing speed." },
		sierra = { "They're starting to slow down.", "They're running out of nerve." },
	},
	["update.arrest_open"] = {
		all = { "Suspect is fading. Close in and hold position.", "Suspect is close to giving up. Close in." },
		kilo = { "Suspect fading. Close in.", "Close in and hold." },
		sierra = { "They've nearly had enough, move in close.", "Almost there, tuck in close to them." },
	},
	["update.yielding"] = {
		all = { "Suspect is yielding. Move up and secure.", "Suspect is pulling over. Move up and secure." },
		kilo = { "Suspect yielding. Secure.", "Pulling over. Secure it." },
		sierra = { "They're pulling over, go secure it.", "That's a surrender, move up and secure." },
	},
	["update.bolted"] = {
		all = { "Suspect is moving again.", "Suspect has taken off again." },
		kilo = { "Suspect moving again.", "Running again." },
		sierra = { "They changed their mind, they're off again.", "Nobody got there in time, they're moving." },
	},
	["update.attach"] = {
		all = { "is attaching to the pursuit.", "is joining the pursuit." },
		kilo = { "attaching.", "joining." },
		sierra = { "is coming to help.", "is joining in." },
	},
	["update.target_ahead"] = {
		all = {
			"Target vehicle is close. Light it up when in position.",
			"You are near the vehicle. Initiate when ready.",
		},
		kilo = { "Target close. Initiate.", "Near the target. Light it up." },
		sierra = {
			"You should see it any second. Lights on when you're behind it.",
			"It's close now, get in behind it.",
		},
	},

	-- stop outcomes -----------------------------------------------------
	["stop.complied"] = {
		all = { "Copy your traffic stop.", "Copy, vehicle is yielding." },
		kilo = { "Copy stop.", "Copy, yielding." },
		sierra = { "Copy that, they're pulling over for you.", "Good, they're stopping. Copy your stop." },
	},
	["stop.warning"] = {
		all = { "Copy, warning issued.", "Copy your warning." },
		kilo = { "Copy warning.", "Warning, copy." },
		sierra = { "Copy, a warning will do it.", "Copy, let them off with a warning." },
	},
	["stop.citation"] = {
		all = { "Copy, citation issued.", "Copy your citation." },
		kilo = { "Copy citation.", "Citation, copy." },
		sierra = { "Copy, citation's on the record.", "Copy, one citation written." },
	},
	["stop.fled"] = {
		all = { "Copy, vehicle is running.", "Copy, the vehicle has fled the stop." },
		kilo = { "Copy, runner.", "Copy, it's running." },
		sierra = { "Copy, so much for cooperating.", "Copy, they've changed their mind." },
	},
	["stop.abandoned"] = {
		all = { "The driver has left. Clear the stop.", "Vehicle has departed. Clear the stop." },
		kilo = { "Driver left. Clear.", "Vehicle gone. Clear it." },
		sierra = { "They got tired of waiting and left.", "The driver drove off, let it go." },
	},

	-- clear, decline ----------------------------------------------------
	["clear.custody"] = {
		all = {
			"code four. Suspect in custody. Resume patrol.",
			"we are code four. Suspect in custody. Resume patrol.",
		},
		kilo = { "code four. In custody. Resume.", "code four. Suspect in custody." },
		sierra = {
			"code four, we have them. Nicely done, back to patrol.",
			"that's code four, suspect in custody. Good work.",
		},
	},
	["clear.lost"] = {
		all = { "code four. Suspect lost. Resume patrol.", "we are code four. Suspect lost. Resume patrol." },
		kilo = { "code four. Suspect lost. Resume.", "code four. Lost them." },
		sierra = {
			"code four, they got away this time. Back to patrol.",
			"that's code four, we lost them. Shake it off.",
		},
	},
	["clear.stop"] = {
		all = { "code four on the traffic stop. Resume patrol.", "traffic stop is code four. Resume patrol." },
		kilo = { "stop is code four. Resume.", "code four on the stop." },
		sierra = { "code four on that stop. Back to patrol.", "that stop is all wrapped up, code four." },
	},
	["clear.cancelled"] = {
		all = { "disregard. Call cancelled. Resume patrol.", "disregard the last call. Resume patrol." },
		kilo = { "disregard. Cancelled.", "cancel that. Resume." },
		sierra = { "never mind that one, it's cancelled.", "you can disregard, that call is off." },
	},
	["decline.other_unit"] = {
		all = { "Copy, another unit is taking it.", "Copy, reassigning to another unit." },
		kilo = { "Copy. Reassigned.", "Copy, another unit has it." },
		sierra = { "No problem, someone else will take it.", "That's fine, I'll pass it along." },
	},

	-- unit (player) acknowledgements -------------------------------------
	["ack.enroute"] = { all = { "Copy, en route.", "Copy, responding." } },
	["ack.on_scene"] = { all = { "On scene.", "Arriving on scene." } },
	["ack.pursuit"] = { all = { "In pursuit, requesting units.", "Vehicle is running. In pursuit." } },
	["ack.stop"] = {
		all = { "Vehicle is yielding. Conducting a traffic stop.", "Traffic stop, vehicle is pulling over." },
	},
	["ack.search"] = { all = { "Lost visual, searching.", "No visual. Searching the area." } },
	["ack.visual"] = { all = { "Visual regained.", "I have visual again." } },
	["ack.secure"] = { all = { "Suspect vehicle stopped. Securing.", "Vehicle is stopped. Moving up." } },
	["ack.code4"] = { all = { "Code four.", "Code four, back in service." } },
	["ack.decline"] = { all = { "Unable to respond.", "Negative, unable." } },
	["ack.request"] = { all = { "Available for a call.", "Requesting a call." } },

	-- tones (not voice) -------------------------------------------------
	["tone.routine"] = { all = { "" } },
	["tone.priority"] = { all = { "" } },
	["tone.emergency"] = { all = { "" } },
	["tone.clear"] = { all = { "" } },
	["tone.chirp"] = { all = { "" } },
}

DispatchLexicon.phrases = phrases

-- True when `id` names a dispatcher personality.
function DispatchLexicon.isVoice(id: string): boolean
	for _, voice in DispatchLexicon.voices do
		if voice.id == id then
			return true
		end
	end
	return false
end

-- The personality to use for a profile setting (falls back to the default).
function DispatchLexicon.resolveVoice(id: string?): string
	if id and DispatchLexicon.isVoice(id) then
		return id
	end
	return DispatchLexicon.defaultVoice
end

-- The phrase variants of a segment for a personality, or nil if the key is unknown.
function DispatchLexicon.variants(voice: string, key: string): { string }?
	local pool = phrases[key]
	if not pool then
		return nil
	end
	return pool[voice] or pool.all
end

return DispatchLexicon
