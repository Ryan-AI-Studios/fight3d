# The sounds of Energy: their names, what cuts a lasting one off, and silence
# without files.
extends RefCounted

const MatchSounds := preload("res://view/sound/match_sounds.gd")
const EnergySounds := preload("res://view/sound/energy_sounds.gd")
const Kit := preload("res://tests/energy_kit.gd")
const Check := preload("res://tests/check.gd")

const NAMES: Array[String] = ["energy_charge", "energy_lock", "beam_fire", "beam_clash",
		"wind_release", "wind_flight", "wind_gone", "wind_deflect", "drawn_breath", "no_energy",
		"storm_open", "storm_draw", "storm_cuts", "storm_sheathe", "storm_click", "storm_burst",
		"mountain_open", "mountain_grow", "mountain_drop", "mountain_land", "mountain_yawn"]

var _heard: Array[String] = []


func run(t: Check) -> void:
	for name: String in NAMES:
		t.ok(MatchSounds.PRIORITY.has(name), "a sound is asked for by the name %s" % name)
	var s := Kit.new()
	var sounds := MatchSounds.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(sounds)
	sounds.player.folder = "res://no_such_folder"
	sounds.player.streams.clear()
	_beam(t, s, sounds)
	_hit_out(t, s, sounds)
	_wind(t, s, sounds)
	_handed_on(t)
	_scene(t, s, sounds)
	t.equal(sounds.player.playing(), [] as Array[int], "without files nothing sounds, and no error")
	(Engine.get_main_loop() as SceneTree).root.remove_child(sounds)
	sounds.free()


# Runs the fight on, hearing every tick. Returns the names in order.
func _listen(s: Kit, sounds: MatchSounds, ticks: int) -> Array[String]:
	_heard = []
	for i: int in ticks:
		var before: int = s.k.events.size()
		s.k.hold(0, 0)
		sounds.observe(s.k.events.slice(before), s.k.state, s.k.rules)
		sounds.frame(false, null)
		_heard.append_array(sounds.played)
	return _heard


func _start(s: Kit, sounds: MatchSounds, name: String, distance: int = 40000) -> Array[String]:
	sounds.clear()
	s.start(distance, 300, 300)
	sounds.observe([], s.k.state, s.k.rules)
	s.press(name)
	sounds.observe(s.k.events, s.k.state, s.k.rules)
	sounds.frame(false, null)
	var first: Array[String] = []
	first.append_array(sounds.played)
	return first


func _beam(t: Check, s: Kit, sounds: MatchSounds) -> void:
	var heard: Array[String] = _start(s, sounds, "Horizon")
	heard.append_array(_listen(s, sounds, 60))
	for name: String in ["energy_charge", "energy_lock", "beam_fire"]:
		t.equal(heard.count(name), 1, "a beam is heard once as %s (%s)" % [name, heard])
	t.ok(heard.find("energy_charge") < heard.find("energy_lock")
			and heard.find("energy_lock") < heard.find("beam_fire"), "in that order")


func _hit_out(t: Check, s: Kit, sounds: MatchSounds) -> void:
	_start(s, sounds, "Horizon")
	_listen(s, sounds, 5)
	var energy := sounds._energy
	s.k.state.fighters[0].attack = ""
	t.ok(energy.stops(s.k.state, s.k.rules).has("energy_charge"), "a charge hit out of is cut off")


# One charge ends on the tick the other begins: the old sound does not play on.
func _handed_on(t: Check) -> void:
	var s := Kit.new()
	s.start(40000, 300, 300)
	var energy := EnergySounds.new()
	s.k.state.fighters[0].attack = "Horizon"
	s.k.state.fighters[0].attack_tick = 3
	energy.stops(s.k.state, s.k.rules)
	s.k.state.fighters[0].attack = ""
	s.k.state.fighters[1].attack = "Horizon"
	s.k.state.fighters[1].attack_tick = 1
	t.ok(energy.stops(s.k.state, s.k.rules).has("energy_charge")
			and energy.cues.any(func(cue: Array) -> bool: return cue[0] == "energy_charge"),
			"a charge that takes over from another is heard alone")


func _wind(t: Check, s: Kit, sounds: MatchSounds) -> void:
	var heard: Array[String] = _start(s, sounds, "Loose Wind")
	heard.append_array(_listen(s, sounds, 30))
	t.ok(heard.has("wind_release") and heard.has("wind_flight"), "the wind leaves and flies (%s)" % [heard])
	t.ok(not heard.has("swing_light"), "and makes no sword's swing")
	s.k.state.projectiles.clear()
	t.ok(sounds._energy.stops(s.k.state, s.k.rules).has("wind_flight"), "its flight ends with it")


func _scene(t: Check, s: Kit, sounds: MatchSounds) -> void:
	var heard: Array[String] = _start(s, sounds, "Eye of the Storm", 18000)
	heard.append_array(_listen(s, sounds, 400))
	var at: int = -1
	for name: String in ["storm_open", "storm_draw", "storm_cuts", "storm_sheathe", "storm_click",
			"storm_burst"]:
		t.equal(heard.count(name), 1, "the scene has %s once (%s)" % [name, heard])
		t.ok(heard.find(name) > at, "after the one before it")
		at = heard.find(name)
	# Skipped: the scene is gone with much of it left.
	_start(s, sounds, "Eye of the Storm", 18000)
	_listen(s, sounds, 60)
	t.ok(int(s.k.state.scene_left) > 1, "the scene is running")
	s.k.state.scene_left = 0
	t.ok(sounds._energy.stops(s.k.state, s.k.rules).has("storm_open"), "a skip cuts its sounds off")
