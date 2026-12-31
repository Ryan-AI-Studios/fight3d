# The sounds: which event asks for which, the limits and silence without files.
# The private sounds are absent in CI, so made ones stand in.
extends RefCounted

const MatchSounds := preload("res://view/sound/match_sounds.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const BusyMatch := preload("res://tests/busy_match.gd")
const Check := preload("res://tests/check.gd")

const NONE: String = "res://no_such_folder"


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	_names(t, rules)
	_player(t)
	_match(t, rules)
	_knockdown(t, rules)
	_busy(t, rules)
	_throw(t, rules)
	_closing(t, rules)
	_duck(t)


static func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


static func _stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 48000
	var data := PackedByteArray()
	data.resize(96000)
	stream.data = data
	return stream


static func _event(id: int, kind: String, who: int = 0, move: String = "",
		tick: int = 1) -> Dictionary:
	return {"id": id, "tick": tick, "kind": kind, "who": who, "x": 0, "y": 0, "z": 0,
			"strength": 0, "move": move}


static func _state(rules: Dictionary, tick: int = 1) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	state.tick = tick
	return state


static func _sounds(folder: String = NONE) -> MatchSounds:
	var sounds := MatchSounds.new()
	_root().add_child(sounds)
	sounds.player.folder = folder
	sounds.player.streams.clear()
	for name: String in MatchSounds.PRIORITY:
		sounds.player.streams[name] = [_stream(), _stream(), _stream()]
	return sounds


static func _done(node: Node) -> void:
	_root().remove_child(node)
	node.free()


func _names(t: Check, rules: Dictionary) -> void:
	var state: Dictionary = _state(rules)
	var moves: Dictionary = rules.fighters[state.fighters[0].who].moves
	var seen: Array[String] = []
	for move: Dictionary in moves.values():
		# A close strike sounds by what strikes: staff_sound_suite.gd has each.
		if move.has("close"):
			continue
		var weight: String = "kick" if move.kind == "kick" else (
				"heavy" if int(move.damage) >= int(rules.combat.heavy_damage) else "light")
		for kind: String in ["swing", "hit"]:
			var name: String = MatchSounds.name_of(_event(1, kind, 0, move.name), state, rules)
			if kind == "swing" and move.name == "Drawn Breath":
				t.equal(name, "drawn_breath", "Drawn Breath swings with a sound of its own")
				continue
			t.equal(name, kind + "_" + weight, "%s of %s" % [kind, move.name])
			if not seen.has(name):
				seen.append(name)
	t.equal(seen.size(), 6, "the moves use all of the swings and hits")
	for pair: Array in [["block", "block"], ["counter", "counter"], ["dash", "dash"],
			["deflected", "deflect"], ["deflect_failed", "deflect_missed"], ["grab", "grab"],
			["escape", "escape"], ["round_start", "round_opens"], ["launch", ""], ["step", ""]]:
		t.equal(MatchSounds.name_of(_event(1, pair[0]), state, rules), pair[1], pair[0])
	t.equal(MatchSounds.name_of(_event(1, "hit", 0, "Throw"), state, rules), "throw_land",
			"a throw's slam")
	t.equal(MatchSounds.name_of(_event(1, "land"), state, rules), "land", "a jump lands")
	state.fighters[0].action = "lie"
	t.equal(MatchSounds.name_of(_event(1, "land"), state, rules), "knockdown", "a body lands")
	# As the round rules will have it: the winner, or 2 for both.
	var match_rules: Dictionary = rules.duplicate(true)
	match_rules.combat.rounds_to_win = 2
	for case: Array in [[[1, 0], "round_won"], [[2, 1], "match_won"], [[2, 2], "round_won"]]:
		state.wins = case[0]
		t.equal(MatchSounds.name_of(_event(1, "round_end", 2), state, match_rules), case[1],
				"a round ends at %s" % [case[0]])


func _player(t: Check) -> void:
	var player := SoundPlayer.new()
	_root().add_child(player)
	player.folder = NONE
	t.ok(not player.play("block", 1, Vector2.ZERO), "no file, no sound")
	t.equal(player.playing(), [] as Array[int], "and nothing is sounding")
	for count: int in [2, 3, 4]:
		var last: int = -1
		var used: Dictionary = {}
		var repeats: int = 0
		for i: int in 200:
			var next: int = player.pick("n%d" % count, count)
			repeats += int(next == last)
			used[next] = true
			last = next
		t.equal(repeats, 0, "%d variants never repeat" % count)
		t.equal(used.size(), count, "all of %d are played" % count)
	for name: String in ["hit_light", "swing_light", "deflect"]:
		player.streams[name] = [_stream(), _stream()]
	for i: int in SoundPlayer.VOICES:
		player.play("swing_light", 1, Vector2.ZERO)
	t.equal(player.playing().size(), SoundPlayer.VOICES, "the voices fill")
	t.ok(player.play("hit_light", 5, Vector2.ZERO), "a hit takes a swing's voice")
	t.equal(player.playing().count(5), 1, "one of them")
	for i: int in SoundPlayer.VOICES:
		player.play("hit_light", 5, Vector2.ZERO)
	t.ok(not player.play("swing_light", 1, Vector2.ZERO), "a swing never takes a hit's")
	t.equal(player.playing().size(), SoundPlayer.VOICES, "never more than the limit")
	player.stop_all()
	var pitches: Array[float] = []
	for i: int in 20:
		player.stop_all()
		player.play("hit_light", 5, Vector2.ZERO)
		pitches.append((player.get_child(0) as AudioStreamPlayer2D).pitch_scale)
	t.ok(pitches.min() < pitches.max(), "the pitch changes")
	t.ok(pitches.min() >= 1.0 - SoundPlayer.PITCH and pitches.max() <= 1.0 + SoundPlayer.PITCH,
			"but only a little")
	player.stop_all()
	player.play("deflect", 7, Vector2.ZERO)
	t.equal((player.get_child(0) as AudioStreamPlayer2D).pitch_scale, 1.0, "a ring keeps its note")
	_done(player)


func _match(t: Check, rules: Dictionary) -> void:
	var sounds: MatchSounds = _sounds()
	var block: Dictionary = _event(10, "block")
	sounds.observe([block], _state(rules), rules)
	sounds.frame(false, null)
	t.equal(sounds.played, ["block"] as Array[String], "heard in the frame after its tick")
	sounds.observe([block], _state(rules), rules)
	sounds.frame(false, null)
	t.equal(sounds.played, [] as Array[String], "a replayed tick is quiet")
	var moves: Dictionary = rules.fighters[0].moves
	var by_weight: Dictionary = {}
	for move: Dictionary in moves.values():
		by_weight[MatchSounds.name_of(_event(1, "hit", 0, move.name), _state(rules), rules)] \
				= move.name
	sounds.observe([_event(11, "hit", 0, by_weight.hit_light),
			_event(12, "hit", 1, by_weight.hit_heavy), _event(13, "swing", 0, by_weight.hit_light)],
			_state(rules), rules)
	sounds.frame(false, null)
	t.equal(sounds.played, ["hit_heavy", "swing_light"] as Array[String],
			"two hits make one sound, the weightier, before the swing")
	sounds.observe([_event(14, "block", 0, "", 2)], _state(rules, 2), rules)
	sounds.observe([_event(15, "grab", 0, "", 9)], _state(rules, 9), rules)
	sounds.frame(false, null)
	t.equal(sounds.played, ["grab"] as Array[String], "ticks caught up leave old sounds out")
	sounds.observe([_event(16, "block", 0, "", 10)], _state(rules, 10), rules)
	sounds.frame(true, null)
	t.equal(sounds.player.playing(), [] as Array[int], "a pause stops them")
	sounds.frame(false, null)
	t.equal(sounds.played, [] as Array[String], "and what waited is gone")
	t.equal(sounds.player.playing(), [] as Array[int], "and nothing starts afterward")
	_done(sounds)


# One knockdown, from the blow to well after the body is up, is heard once and
# when the body meets the floor.
func _knockdown(t: Check, rules: Dictionary) -> void:
	var sounds: MatchSounds = _sounds()
	var state: Dictionary = _state(rules)
	state.fighters[1].action = "fall"
	state.fighters[1].action_tick = 1
	sounds.observe([_event(20, "knockdown")], state, rules)
	var heard: Array[int] = []
	for tick: int in range(1, 60):
		if tick > 1:
			state.tick = tick
			state.fighters[1].action_tick = tick
			if tick >= int(rules.combat.fall_ticks):
				state.fighters[1].action = "lie"
			sounds.observe([], state, rules)
		sounds.frame(false, null)
		if sounds.played.has("knockdown"):
			heard.append(tick)
		sounds.played.clear()
	t.equal(heard, [int(rules.combat.fall_ticks) - MatchSounds.FLOOR_EARLY] as Array[int],
			"once, as the body meets the floor")
	_done(sounds)


# A real fight, with no sound files and then with them: the rules never hear.
func _busy(t: Check, rules: Dictionary) -> void:
	var sounds: MatchSounds = _sounds()
	var silent: MatchSounds = _sounds()
	silent.player.streams.clear()
	var state: Dictionary = Match.new_state(rules)
	var twin: Dictionary = Match.new_state(rules)
	var inputs := BusyMatch.new()
	var counts: Dictionary = {}
	for tick: int in 1500:
		var words: Array = inputs.words(state)
		var events: Array = Match.advance(state, rules, words)
		Match.advance(twin, rules, words)
		for each: MatchSounds in [sounds, silent]:
			each.observe(events, state, rules)
			each.frame(false, null)
		for name: String in sounds.played:
			counts[name] = counts.get(name, 0) + 1
		sounds.played.clear()
	t.ok(state == twin, "the sounds change nothing in the match")
	t.equal(silent.player.playing(), [] as Array[int], "without files nothing sounds")
	for name: String in ["swing_light", "hit_light", "hit_heavy", "knockdown"]:
		t.ok(counts.get(name, 0) > 0, "a busy match has %s (%s)" % [name, counts])
	_done(sounds)
	_done(silent)


# A real throw: the grab is soft, and the strong sound waits for the body to meet
# the floor, on the tick the slam is drawn.
func _throw(t: Check, rules: Dictionary) -> void:
	var sounds: MatchSounds = _sounds()
	var state: Dictionary = Match.new_state(rules)
	state.fighters[0].x = -5000
	state.fighters[1].x = 5000
	var heard: Dictionary = {}
	var slam: int = -1
	var thrown: int = -1
	for tick: int in range(1, 100):
		var events: Array = Match.advance(state, rules, [InputWord.THROW if tick == 1 else 0, 0])
		for event: Dictionary in events:
			if event.kind == "hit" and event.move == "Throw":
				thrown = tick
		if thrown > 0 and slam < 0 and (state.fighters[1].action != "fall" or int(
				state.fighters[1].action_tick) >= int(rules.combat.fall_ticks) - 1):
			slam = tick
		sounds.observe(events, state, rules)
		sounds.frame(false, null)
		for name: String in sounds.played:
			heard[name] = heard.get(name, []) + [tick]
		sounds.played.clear()
	t.ok(heard.has("grab") and thrown > 0, "a throw is made (%s)" % heard)
	t.ok(slam > thrown, "the body lands later than the grab ends")
	t.equal(heard.get("throw_land", []), [slam], "the strong sound is on the landing")
	t.ok(not heard.has("knockdown"), "and there is only the one")
	_done(sounds)


func _closing(t: Check, rules: Dictionary) -> void:
	var sounds: MatchSounds = _sounds()
	var state: Dictionary = _state(rules)
	var moves: Array = rules.fighters[0].moves.values()
	for phase: String in ["closing", "over"]:
		state.phase = phase
		for move: Dictionary in moves:
			sounds.observe([_event(state.tick * 256, "swing", 0, move.name, state.tick)], state, rules)
			sounds.frame(false, null)
			t.equal(sounds.played, [] as Array[String], "no swing while %s: %s" % [phase, move.name])
			state.tick += 1
	sounds.observe([_event(1, "land", 0, "", state.tick)], state, rules)
	sounds.frame(false, null)
	t.equal(sounds.played, ["land"] as Array[String], "other things are still heard")
	_done(sounds)


func _duck(t: Check) -> void:
	var player := SoundPlayer.new()
	_root().add_child(player)
	for name: String in ["hit_heavy", "deflect"]:
		player.streams[name] = [_stream()]
	var first := player.get_child(0) as AudioStreamPlayer2D
	var second := player.get_child(1) as AudioStreamPlayer2D
	var third := player.get_child(2) as AudioStreamPlayer2D
	player.play("hit_heavy", 6, Vector2.ZERO)
	t.ok(is_equal_approx(first.volume_db, SoundPlayer.GAIN), "full at first")
	player.play("deflect", 7, Vector2.ZERO)
	t.ok(is_equal_approx(second.volume_db, SoundPlayer.GAIN), "a Deflect is no louder than the rest")
	t.ok(is_equal_approx(first.volume_db, SoundPlayer.GAIN - SoundPlayer.DUCK_DB), "what sounds is lowered")
	player.play("hit_heavy", 6, Vector2.ZERO)
	t.ok(is_equal_approx(third.volume_db, first.volume_db), "and what starts under it")
	player.advance(SoundPlayer.DUCK_HOLD + SoundPlayer.DUCK_BACK)
	t.ok(is_equal_approx(first.volume_db, SoundPlayer.GAIN), "then they come back")
	t.ok(is_equal_approx(third.volume_db, SoundPlayer.GAIN), "all of them")
	_done(player)
