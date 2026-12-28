# Faults found in review of the Energy view, computer and sounds, one check each.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strikes := preload("res://tests/energy_kit.gd")
const Computer := preload("res://modes/computer/computer.gd")
const Dummy := preload("res://modes/practice/dummy.gd")
const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Scene := preload("res://view/energy/ultimate_scene.gd")
const ScreenPass := preload("res://view/effects/screen.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")
const EnergySounds := preload("res://view/sound/energy_sounds.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")


func run(t: Check) -> void:
	_low_blow_before_a_shot(t)
	_too_late_to_deflect(t)
	_dummy_counts_the_shot_s_size(t)
	_end_inside_the_wall(t)
	_drain_after_a_held_one(t)
	_one_charge_ends(t)
	_dark_sword_without_cloth(t)
	await _nothing_left_sounding(t)


# A shot this many ticks from the computer, as its own estimate has it.
func _shot_at(computer: Computer, state: Dictionary, rules: Dictionary, ticks: int) -> void:
	var speed: int = rules.fighters[0].moves["Loose Wind"].speed
	var away: int = speed * (ticks + int(computer.mind.sight.delay)) + int(rules.movement.body_radius)
	state.projectiles.assign([{"who": 0, "move": "Loose Wind",
			"x": int(state.fighters[1].x) - away, "y": 8750, "z": 0, "vx": speed, "vz": 0}])


func _low_blow_before_a_shot(t: Check) -> void:
	var s := Strikes.new()
	s.start(16000, 0, 0)
	var computer := Computer.new(s.k.rules, "hard", 1, 1)
	computer.mind.level = computer.mind.level.duplicate()
	computer.mind.level.merge({"defend_percent": 100, "right_guard_percent": 100,
			"sidestep_percent": 0, "deflect_percent": 0, "punish_percent": 0, "slow_ticks": 0}, true)
	var state: Dictionary = s.k.state
	var moves: Dictionary = s.k.rules.fighters[0].moves
	var seen_in: int = int(computer.mind.sight.delay) + 3
	var low: String = ""
	for name: String in moves:
		var move: Dictionary = moves[name]
		if low == "" and move.height == "low" and move.kind in ["horizontal", "vertical"] \
				and int(move.start) > seen_in:
			low = name
	state.fighters[0].attack = low
	state.fighters[0].action = "attack"
	_shot_at(computer, state, s.k.rules, 12)
	var word: int = 0
	for i: int in int(computer.mind.sight.delay) + 1:
		state.tick = int(state.tick) + 1
		state.fighters[0].attack_tick = i + 1
		computer._energy._answer = "guard"
		word = computer.word(state)
	t.equal(word & (InputWord.GUARD | InputWord.DOWN), InputWord.GUARD | InputWord.DOWN,
			"a low %s landing before the shot is guarded low" % low)


func _too_late_to_deflect(t: Check) -> void:
	for ticks: int in [1, 0]:
		var s := Strikes.new()
		s.start(16000, 0, 0)
		var computer := Computer.new(s.k.rules, "hard", 1, 1)
		var state: Dictionary = s.k.state
		state.fighters[1].held = Intent.TOWARD
		_shot_at(computer, state, s.k.rules, ticks)
		var word: int = 0
		for i: int in int(computer.mind.sight.delay) + 1:
			computer.mind.look(state)
			state.tick = int(state.tick) + 1
		computer._energy._answer = "deflect"
		word = computer._energy.answer_shot()
		t.equal(word, InputWord.GUARD, "with toward held %d ticks out, a guard" % ticks)


func _dummy_counts_the_shot_s_size(t: Check) -> void:
	var s := Strikes.new()
	s.start(16000, 100, 100)
	var dummy := Dummy.new()
	dummy.use("deflect", s.k.rules)
	var state: Dictionary = s.k.state
	var move: Dictionary = s.k.rules.fighters[0].moves["Loose Wind"]
	var away: int = int(s.k.rules.movement.body_radius) + int(move.cover) + 5 * int(move.speed)
	state.projectiles.append({"who": 0, "move": "Loose Wind", "x": int(state.fighters[1].x) - away,
			"y": 8750, "z": 0, "vx": move.speed, "vz": 0})
	t.ok(dummy.word(state, s.k.rules) & InputWord.GUARD != 0,
			"five ticks before the shot's edge arrives the dummy deflects")


func _end_inside_the_wall(t: Check) -> void:
	var s := Strikes.new()
	# Smaller than the game's arena, where one of the ways there were always fitted.
	var rules: Dictionary = s.k.rules.duplicate(true)
	rules.arena.radius = 50000
	var limit: float = float(rules.arena.radius) / 10000.0 - Scene.INSIDE
	var out: int = int(rules.arena.radius) - int(rules.movement.body_radius)
	var worst: float = 0.0
	s.start(16000, 0, 0)
	var state: Dictionary = s.k.state
	state.scene_by = [1, 0]
	state.scene_left = 1
	for place: int in 36:
		for turn: int in 36:
			var at := Vector2.from_angle(TAU * place / 36.0) * out
			var back := Vector2.from_angle(TAU * turn / 36.0) * 7000.0
			state.fighters[1].merge({"x": roundi(at.x), "z": roundi(at.y)}, true)
			state.fighters[0].merge({"x": roundi(at.x - back.x), "z": roundi(at.y - back.y)}, true)
			worst = maxf(worst, Scene.places(state, rules)[2].length())
	t.ok(worst <= limit + 0.001, "he ends inside the wall from anywhere: %.3f of %.3f" % [worst, limit])


func _drain_after_a_held_one(t: Check) -> void:
	var screen := ScreenPass.new()
	screen.hold_drain(0.5, Color.BLUE)
	screen.set_drain(true, Color.BLUE)
	for i: int in 60:
		screen.advance(1.0 / 60.0, null)
	t.equal(screen.drain, 1.0, "a drain asked for after a held one runs its course")
	screen.free()


func _one_charge_ends(t: Check) -> void:
	var s := Strikes.new()
	s.start(40000, 300, 300)
	var sounds := EnergySounds.new()
	for i: int in 2:
		s.k.state.fighters[i].attack = "Horizon"
		s.k.state.fighters[i].attack_tick = 2
	sounds.stops(s.k.state, s.k.rules)
	t.equal(sounds.cues.map(func(cue: Array) -> Variant: return cue[3]), [0, 1],
			"each charge is its fighter's")
	s.k.state.fighters[0].attack = ""
	var cut: Array[String] = sounds.stops(s.k.state, s.k.rules)
	t.equal([cut, sounds.ended], [[], [["energy_charge", 0]]], "and ends alone")


func _dark_sword_without_cloth(t: Check) -> void:
	var fighter := ModelFighter.new()
	var sword := ShaderMaterial.new()
	fighter._lit.assign([null, sword])
	fighter.energy(1.0, false)
	t.equal(sword.get_shader_parameter("energy"), 0.0, "a throw from the hand leaves the sword dark")
	fighter.free()


func _nothing_left_sounding(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player := SoundPlayer.new()
	tree.root.add_child(player)
	player.streams["tone"] = [AudioStreamWAV.new()]
	for who: int in 2:
		player.play("tone", 1, Vector2.ZERO, who)
	player.stop("tone", 0)
	t.equal([player._voices[0].playing, player._voices[1].playing], [false, true],
			"one fighter's sound is stopped alone")
	tree.root.remove_child(player)
	t.ok(player._voices.all(func(voice: AudioStreamPlayer2D) -> bool: return voice.stream == null)
			and player.streams.is_empty(), "leaving the tree lets go of every sound")
	player.free()
	await tree.process_frame
