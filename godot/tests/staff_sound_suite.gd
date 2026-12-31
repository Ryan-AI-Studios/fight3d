# Which sound each move of both fighters asks for at its swing, at its hit and at
# a block: the weapon decides. Without files, as every public run is.
extends RefCounted

const MatchSounds := preload("res://view/sound/match_sounds.gd")
const Sound := preload("res://tests/sound_suite.gd")
const Loader := preload("res://data/loader.gd")
const Rounds := preload("res://sim/rounds.gd")
const Check := preload("res://tests/check.gd")

## What strikes and how hard, for every move: "blade", "staff", "kick" (a foot,
## both feet or the body), "claw", "sent" (what the staff sends out) or "breath".
const ITSUKI: Dictionary = {
	"First Wind": "blade light", "Second Wind": "blade light", "Falling Leaf": "blade heavy",
	"Straight Cut": "blade light", "Returning Cut": "blade heavy", "Heel": "kick",
	"Crosswind": "blade light", "Long Thrust": "blade light", "Gate Kick": "kick",
	"Turning Tide": "blade heavy", "Rising Moon": "blade light", "Back Heel": "kick",
	"Reed Cutter": "blade light", "Root Splitter": "blade light", "Ankle Tap": "kick",
	"Leaping Arc": "blade light", "Heaven Splitter": "blade heavy", "Flying Knee": "kick",
	"Passing Cut": "blade heavy", "Storm Lunge": "blade heavy", "Slide": "kick",
	"Air Cut": "blade light", "Air Drop": "blade light", "Air Kick": "kick",
	"Lee Side": "kick", "Short Answer": "knock light", "Threshold": "kick",
	"Loose Wind": "blade light", "Horizon": "blade heavy", "Drawn Breath": "breath",
	"Eye of the Storm": "blade heavy",
}
const SHIHOU: Dictionary = {
	"Lazy Swing": "staff light", "Other Way": "staff light", "Pole Drop": "staff light",
	"Double Drop": "staff light", "Scratch": "claw", "Scratch Scratch": "claw",
	"Millwheel": "staff light", "Stone Poke": "staff light", "Shoulder Roll": "kick",
	"Tail Feint": "staff heavy", "Skyhook": "staff light", "Grass Sweep": "staff light",
	"Toe Crusher": "staff light", "Low Swipe": "claw", "Monkey Leap": "staff light",
	"Mountain Fall": "staff heavy", "Two-Foot Stamp": "kick", "Tumbling Swing": "staff light",
	"Vaulting Kick": "kick", "Baseball Slide": "kick", "Air Swing": "staff light",
	"Air Smash": "staff light", "Air Kick": "kick", "Spat Pebble": "sent light",
	"Jade Pillar": "sent heavy", "Five Finger Mountain": "staff heavy",
	"Stone Rhythm": "staff light", "Root and Branch": "staff heavy", "Circling Kick": "kick",
	"Felled Tree": "staff heavy", "Dive Kick": "kick",
	"Elbow Room": "kick", "Stub": "staff light", "Knock Knock": "kick",
}


func run(t: Check) -> void:
	for pair: Array in [["itsuki", "itsuki"], ["itsuki", "shihou"], ["shihou", "itsuki"],
			["shihou", "shihou"]]:
		var typed: Array[String] = []
		typed.assign(pair)
		_moves(t, Loader.load_rules(typed).rules)
	var rules: Dictionary = Loader.load_rules(["itsuki", "shihou"]).rules
	_asked_for(t, rules)


# Every move of the first fighter, against the second.
func _moves(t: Check, rules: Dictionary) -> void:
	var state: Dictionary = Sound._state(rules)
	var mine: Dictionary = rules.fighters[0]
	var staffed: bool = mine.name == "Shihou"
	var guarded: bool = rules.fighters[1].name == "Shihou"
	var table: Dictionary = SHIHOU if staffed else ITSUKI
	t.equal(mine.moves.size(), table.size(), "%s: the table has every move" % mine.name)
	for move: Dictionary in mine.moves.values():
		var said: PackedStringArray = str(table.get(move.name, "?")).split(" ")
		var by: String = said[0]
		var weight: String = "_" + said[1] if said.size() > 1 else ""
		var swing: String = {"blade": "swing" + weight, "staff": "staff_swing" + weight,
				"kick": "swing_kick", "claw": "swing_kick", "knock": "swing_kick", "breath": "drawn_breath"}.get(by, "")
		var hit: String = {"blade": "hit" + weight, "staff": "staff_hit" + weight,
				"sent": "staff_hit" + weight, "knock": "staff_hit" + weight,
				"kick": "hit_kick", "claw": "claw_hit",
				"breath": "hit_heavy"}.get(by, "?")
		var block: String = "staff_block" if guarded or (staffed and by == "staff") else "block"
		var who: String = "%s's %s against %s" % [mine.name, move.name, rules.fighters[1].name]
		# What is sent out leaves with a sound of its own, not with a swing.
		if not move.kind in ["projectile", "beam"]:
			t.equal(MatchSounds.name_of(Sound._event(1, "swing", 0, move.name), state, rules),
					swing, who + " at the swing")
		t.equal(MatchSounds.name_of(Sound._event(1, "hit", 0, move.name), state, rules),
				hit, who + " at the hit")
		t.equal(MatchSounds.name_of(Sound._event(1, "block", 0, move.name), state, rules),
				block, who + " at a block")


# The names have a priority, a copy's blow keeps the staff, two hits on one tick
# are one sound, and a swing after the round is decided is silent.
func _asked_for(t: Check, rules: Dictionary) -> void:
	for name: String in ["staff_swing_light", "staff_swing_heavy", "staff_hit_light",
			"staff_hit_heavy", "staff_block", "claw_hit"]:
		t.ok(MatchSounds.PRIORITY.has(name), "a sound is asked for by the name %s" % name)
	var state: Dictionary = Sound._state(rules)
	var copy: Dictionary = Sound._event(1, "hit", 1, "Lazy Swing")
	copy.echo = true
	t.equal(MatchSounds.name_of(copy, state, rules), "staff_hit_light", "a stone copy's blow")
	var sounds: MatchSounds = Sound._sounds()
	sounds.observe([Sound._event(1, "hit", 0, "First Wind"),
			Sound._event(2, "hit", 1, "Mountain Fall")], state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played, ["staff_hit_heavy", "thud_heavy"] as Array[String],
			"the weightiest hit alone, over its thud")
	sounds.clear()
	state.phase = Rounds.OVER
	sounds.observe([Sound._event(1, "swing", 1, "Lazy Swing")], state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played, [] as Array[String], "no swing is heard once the round is decided")
	Sound._done(sounds)
