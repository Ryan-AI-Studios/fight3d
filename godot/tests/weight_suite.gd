# What a blow weighs: its thud, the step back of the other sounds and the quiet
# before a scene strikes. The private sounds are absent in CI, so made ones stand
# in.
extends RefCounted

const Weight := preload("res://view/sound/weight.gd")
const MatchSounds := preload("res://view/sound/match_sounds.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")
const Loader := preload("res://data/loader.gd")
const Sound := preload("res://tests/sound_suite.gd")
const Check := preload("res://tests/check.gd")




func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	_tiers(t, rules)
	_throw(t, rules)
	_thuds(t, rules)
	_scene(t, rules)
	_together(t, rules)
	_duck(t)


static func moves(rules: Dictionary) -> Array:
	var light: String = ""
	var heavy: String = ""
	for move: Dictionary in rules.fighters[0].moves.values():
		if int(move.get("scene", 0)) > 0:
			continue
		if int(move.damage) >= int(rules.combat.heavy_damage):
			heavy = move.name
		else:
			light = move.name
	return [light, heavy]


func _tiers(t: Check, rules: Dictionary) -> void:
	var light: String = moves(rules)[0]
	var heavy: String = moves(rules)[1]
	var weight := Weight.new()
	var state: Dictionary = Sound._state(rules)
	for case: Array in [[["hit"], light, "light"], [["hit"], heavy, "heavy"],
			[["counter", "hit"], light, "light"], [["counter", "hit"], heavy, "counter"],
			[["hit", "launch"], light, "launch"], [["block"], heavy, "block"]]:
		var events: Array = []
		for kind: String in case[0]:
			events.append(Sound._event(events.size() + 1, kind, 0, case[1]))
		weight.read(events, state, rules)
		t.equal(weight.blows.size(), 1, "%s is one blow" % [case[0]])
		t.equal(weight.blows[0].tier, case[2], "%s with %s" % [case[0], case[1]])
		t.equal([weight.blows[0].by, weight.blows[0].on], [0, 1], "from and to")
	state.fighters[1].health = 0
	weight.read([Sound._event(9, "hit", 0, light)], state, rules)
	var endless: bool = int(rules.combat.endless) != 0
	t.equal(weight.blows[0].tier, "light" if endless else "last", "the blow that ends a round")
	weight.read([Sound._event(10, "hit", 0, light)], state, rules)
	t.equal(weight.blows[0].tier, "light", "but not one on a body that is down already")


func _throw(t: Check, rules: Dictionary) -> void:
	var weight := Weight.new()
	var state: Dictionary = Sound._state(rules)
	weight.read([Sound._event(1, "hit", 0, "Throw")], state, rules)
	t.equal(weight.blows, [], "a throw weighs nothing as it takes hold")
	weight.slam(1, Vector3.ONE)
	t.equal(weight.blows.size(), 1, "but as he lands")
	t.equal(weight.blows[0].tier, "slam", "as a slam")
	weight.blows = []
	weight.slam(1, Vector3.ONE)
	t.equal(weight.blows, [], "once")


func _thuds(t: Check, rules: Dictionary) -> void:
	var light: String = moves(rules)[0]
	var heavy: String = moves(rules)[1]
	var sounds: MatchSounds = Sound._sounds()
	var state: Dictionary = Sound._state(rules)
	sounds.observe([Sound._event(1, "hit", 0, light)], state, rules)
	sounds.frame(false, null)
	t.ok(not sounds.played.any(func(name: String) -> bool: return name.begins_with("thud")),
			"a light hit has no thud")
	var both: Array = [Sound._event(2, "hit", 0, heavy), Sound._event(3, "hit", 1, heavy),
			Sound._event(4, "launch", 1, heavy)]
	sounds.observe(both, state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played.filter(func(name: String) -> bool: return name.begins_with("thud")),
			["thud_launch"] as Array[String], "one thud, the weightier")
	sounds.observe(both, state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played, [] as Array[String], "a replayed tick has none")
	for name: String in MatchSounds.HITS:
		t.ok(SoundPlayer.STRIKES.has(name), "%s never steps back under its own blow" % name)
	for name: String in Weight.THUD.values():
		t.ok(MatchSounds.PRIORITY.has(name) and SoundPlayer.STRIKES.has(name), "%s is known" % name)
	Sound._done(sounds)


# What shares a frame: a slam with a heavy hit, a dash with a blow, and a hit
# told too late to be heard.
func _together(t: Check, rules: Dictionary) -> void:
	var heavy: String = moves(rules)[1]
	var sounds: MatchSounds = Sound._sounds()
	var state: Dictionary = Sound._state(rules)
	state.fighters[1].action = "fall"
	state.fighters[1].action_tick = 1
	sounds.observe([Sound._event(1, "hit", 0, "Throw")], state, rules)
	sounds.frame(false, null)
	state.tick = int(rules.combat.fall_ticks)
	state.fighters[1].action_tick = state.tick
	sounds.observe([Sound._event(2, "hit", 0, heavy, state.tick)], state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played.filter(func(name: String) -> bool: return name.begins_with("thud")),
			["thud_slam"] as Array[String], "the lighter thud is dropped")
	t.ok(sounds.played.has("hit_heavy") and sounds.played.has("throw_land"), "and no hit sound")
	sounds.clear()
	state = Sound._state(rules, 20)
	sounds.observe([Sound._event(3, "hit", 0, heavy, 2)], state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played, [] as Array[String], "a hit told too late has neither hit nor thud")
	sounds.observe([Sound._event(4, "hit", 0, heavy, 20), Sound._event(5, "swing", 0, heavy, 20),
			Sound._event(6, "dash", 1, "", 20)], state, rules)
	sounds.frame(false, null)
	var levels: Dictionary = {}
	for i: int in sounds.player.get_child_count():
		var voice := sounds.player.get_child(i) as AudioStreamPlayer2D
		if voice.playing:
			levels[sounds.player._names[i]] = voice.volume_db
	var swing: String = MatchSounds.name_of(Sound._event(5, "swing", 0, heavy), state, rules)
	t.equal(levels.get(swing), levels.hit_heavy, "the blow's own swing is full")
	t.ok(levels.dash < levels.hit_heavy, "a dash beside it steps back")
	Sound._done(sounds)


func _duck(t: Check) -> void:
	var player := SoundPlayer.new()
	Sound._root().add_child(player)
	for name: String in ["swing_light", "hit_heavy"]:
		player.streams[name] = [Sound._stream()]
	player.play("swing_light", 1, Vector2.ZERO)
	player.play("hit_heavy", 6, Vector2.ZERO)
	var other := player.get_child(0) as AudioStreamPlayer2D
	var own := player.get_child(1) as AudioStreamPlayer2D
	var full: float = own.volume_db
	player.duck(3.0)
	t.ok(is_equal_approx(other.volume_db, full - 3.0), "the others step back")
	t.equal(own.volume_db, full, "the hit's own sounds stay full")
	player.duck(6.0)
	player.duck(3.0)
	t.ok(is_equal_approx(other.volume_db, full - 6.0), "a lighter blow inside a heavier keeps it down")
	for i: int in 10:
		player.advance(0.1)
		player.duck(3.0)
		t.ok(other.volume_db <= full - 2.99, "a flurry does not come up between its hits")
	player.advance(SoundPlayer.BLOW_HOLD + SoundPlayer.BLOW_BACK)
	t.equal(other.volume_db, full, "and then it is back")
	player.duck(6.0)
	player.play("swing_light", 1, Vector2.ZERO, -1, true)
	t.equal((player.get_child(2) as AudioStreamPlayer2D).volume_db, full, "the blow's own swing is full")
	player.duck(6.0)
	t.ok((player.get_child(2) as AudioStreamPlayer2D).volume_db < full, "until the next blow")
	player.streams["wind_flight"] = [Sound._stream()]
	player.stop_all()
	player.play("wind_flight", 3, Vector2.ZERO)
	player.play("swing_light", 1, Vector2.ZERO)
	player.hush(true)
	t.ok(is_equal_approx(other.volume_db, full - SoundPlayer.HUSH_DB), "a lasting sound is hushed")
	t.equal(own.volume_db, full, "nothing else is")
	player.hush(false)
	t.equal(other.volume_db, full, "and it comes back")
	Sound._done(player)


# An Ultimate's scene: quiet just before it strikes, and felt once as it does. One
# skipped before then is not felt.
func _scene(t: Check, rules: Dictionary) -> void:
	var state: Dictionary = Sound._state(rules)
	var total: int = 0
	for move: Dictionary in rules.fighters[0].moves.values():
		total = maxi(total, int(move.get("scene", 0)))
	var moment: int = Weight.ULTIMATE_AT[rules.fighters[0].name]
	state.scene_by = [1, 0]
	var weight := Weight.new()
	var felt: Array = []
	var hushed: Array = []
	for now: int in total:
		state.tick = 100 + now
		state.scene_left = total - now
		weight.read([], state, rules)
		felt.append_array(weight.blows)
		if weight.hush:
			hushed.append(now)
	t.equal(felt.size(), 1, "felt once")
	t.equal([felt[0].tier, felt[0].by, felt[0].on], ["slam", 0, 1], "as the hardest, by the struck")
	t.equal([hushed[0], hushed[-1]], [moment - Weight.HUSH_TICKS, moment - 1], "hushed before it")
	weight = Weight.new()
	state.scene_left = total - 10
	weight.read([], state, rules)
	state.scene_left = 0
	state.scene_by = [0, 0]
	weight.read([], state, rules)
	t.equal(weight.blows, [], "a skipped scene is not felt")
