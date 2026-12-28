# Free Practice: recording and repeating, reset, the dummy's habits, health and
# the clock, and its menu.
extends RefCounted

const Check := preload("res://tests/check.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const Recorder := preload("res://modes/practice/recorder.gd")
const Dummy := preload("res://modes/practice/dummy.gd")
const InputLog := preload("res://modes/practice/input_log.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const StateHash := preload("res://session/state_hash.gd")
const Replay := preload("res://session/replay.gd")

const L: int = InputWord.LEFT
const R: int = InputWord.RIGHT
const H: int = InputWord.HORIZONTAL

var _screen: int = 0


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var game := PracticeMatch.new()
	tree.root.add_child(game)
	game.set_physics_process(false)
	game.input_source = func(player: int) -> int: return _screen if player == 0 else 0
	_recording(t, game)
	_reset(t, game)
	_health(t, game)
	_recorded_defense(t, game)
	_menu(t, game)
	tree.root.remove_child(game)
	game.queue_free()
	_dummies(t)
	_recorder_limit(t)
	await tree.process_frame


func _play(game: PracticeMatch, word: int, ticks: int) -> void:
	_screen = word
	for i: int in ticks:
		game.step(game._words())


# What the dummy does, tick by tick, without saying where on screen.
func _watch(game: PracticeMatch, ticks: int) -> Array:
	var seen: Array = []
	_screen = 0
	for i: int in ticks:
		game.step(game._words())
		var me: Dictionary = game.session.state.fighters[1]
		var other: Dictionary = game.session.state.fighters[0]
		seen.append([me.action, me.attack, absi(int(me.x) - int(other.x))])
	return seen


func _recording(t: Check, game: PracticeMatch) -> void:
	game.reset_positions()
	game.toggle_record()
	# The dummy stands on the right, so screen left walks it toward the player.
	_play(game, L, 30)
	_play(game, 0, 5)
	_play(game, H, 2)
	_play(game, 0, 40)
	game.toggle_record()
	t.equal(game.recorder.frames.size(), 77, "every tick is kept")
	t.equal(game.recorder.frames[0], R, "as toward, whichever way that was")
	t.equal(game.session.state.fighters[0].word, 0, "the player waits while recording")
	game.reset_positions()
	game.recorder.play(false)
	var first: Array = _watch(game, 77)
	t.equal(game.recorder.state, Recorder.IDLE, "played once, it stops")
	t.ok(first.any(func(s: Array) -> bool: return s[1] != ""), "the dummy attacks as recorded")
	t.ok(first[29][2] < 30000, "after walking in")
	game.reset_positions()
	for fighter: Dictionary in game.session.state.fighters:
		fighter.x = -int(fighter.x)
		fighter.facing = (2048 - int(fighter.facing)) & 4095
		fighter.side = -int(fighter.side)
		fighter.up_side = -int(fighter.up_side)
	game.recorder.play(false)
	t.ok(_watch(game, 77) == first, "it plays the same after the sides are changed")
	game.recorder.play(true)
	_watch(game, 200)
	t.equal(game.recorder.state, Recorder.PLAYING, "on a loop it goes on")
	game.toggle_play()
	t.equal(game.recorder.state, Recorder.IDLE, "until stopped")


func _start_of(game: PracticeMatch) -> int:
	var state: Dictionary = game.session.state.duplicate(true)
	state.tick = 0
	return StateHash.of(state)


func _reset(t: Check, game: PracticeMatch) -> void:
	game.reset_positions()
	var clean: int = _start_of(game)
	t.equal(clean, StateHash.of(Match.new_state(game.session.rules)), "reset is a fresh start")
	_play(game, InputWord.UP | H, 25)
	_play(game, InputWord.JUMP, 3)
	game.reset_positions()
	t.equal(_start_of(game), clean, "the same every time")
	var edge: int = int(game.session.rules.arena.radius) - int(game.session.rules.movement.body_radius)
	for held: int in [L, R, InputWord.UP, InputWord.DOWN]:
		game.reset_positions(held)
		var far: int = 0
		for fighter: Dictionary in game.session.state.fighters:
			var x: int = fighter.x
			var z: int = fighter.z
			t.ok(x * x + z * z <= (edge + 1) * (edge + 1), "inside the arena")
			far = maxi(far, x * x + z * z)
		t.ok(far > (edge - 100) * (edge - 100), "with a back to the wall: %d" % held)
		var at: int = _start_of(game)
		game.reset_positions(held)
		t.equal(_start_of(game), at, "and the same every time")
	game.reset_positions(R)
	t.ok(game.session.state.fighters[1].x > game.session.state.fighters[0].x, "still left and right")


func _health(t: Check, game: PracticeMatch) -> void:
	game.reset_positions()
	game.session.state.fighters[0].x = -7000
	game.session.state.fighters[1].x = 7000
	var clock: int = game.session.state.clock
	_play(game, H, 2)
	_play(game, 0, 16)
	t.ok(game.session.state.fighters[1].health < 1000, "the dummy is hurt")
	t.equal(game.last_combo, [1, 50] as Array[int], "the combo is kept")
	t.ok(game.input_log.text().contains("H"), "and the inputs are listed")
	_play(game, 0, 120)
	t.equal(game.session.state.fighters[1].health, 1000, "and whole again a moment later")
	t.equal(game.session.state.clock, clock, "the clock stands still")
	game.session.state.fighters[1].health = 0
	_play(game, 0, 120)
	t.ok(game.hud.banner_text() == "" and game.session.state.fighters[1].health == 1000
			and game.session.state.phase == "fight", "no knockouts")
	_replayed(t, game)


# A practice match replays exactly, through no health and health coming back.
func _replayed(t: Check, game: PracticeMatch) -> void:
	game.reset_positions()
	var start: Dictionary = game.session.state.duplicate(true)
	start.fighters[0].x = -7000
	start.fighters[1].x = 7000
	start.fighters[1].health = 40
	game.restart(start)
	var from: Dictionary = game.session.start
	var rules: Dictionary = game.session.rules
	var down: bool = false
	for i: int in 400:
		_screen = H if i < 2 else 0
		game.step(game._words())
		down = down or game.session.state.fighters[1].health == 0
	_screen = 0
	t.ok(down and game.session.state.fighters[1].health == 1000, "down to nothing and back")
	var replayed: Dictionary = Replay.play(rules, from, game.session.confirmed_inputs)
	t.equal(StateHash.of(replayed), StateHash.of(game.session.state), "its words replay practice")
	t.equal(rules.combat.endless, 1, "by a setting of the rules")


# A Throw and a Deflect are recorded and played like any input.
func _recorded_defense(t: Check, game: PracticeMatch) -> void:
	game.reset_positions()
	game.toggle_record()
	_play(game, InputWord.THROW, 2)
	_play(game, 0, 60)
	_play(game, InputWord.GUARD | L, 2)
	_play(game, 0, 40)
	game.toggle_record()
	game.reset_positions()
	game.recorder.play(false)
	var actions: Array = _watch(game, 104).map(func(s: Array) -> String: return s[0])
	t.ok(actions.has("throw") and actions.has("deflect"), "the dummy throws and Deflects as recorded")
	# The last tick of a full recording is the dummy's in the input list too.
	game.reset_positions()
	game.toggle_record()
	_play(game, 0, 599)
	_play(game, H, 1)
	t.ok(game.recorder.state == Recorder.IDLE and game.recorder.frames.back() == H
			and game.input_log.text().begins_with(" 1   H"), "the last tick is logged")


func _dummy_defense(t: Check, rules: Dictionary) -> void:
	var strike := Strike.new()
	var dummy := Dummy.new()
	for case: Array in [["deflect", H, "deflected"], ["break", InputWord.THROW, "escape"],
			["stand", InputWord.THROW, "grab"]]:
		dummy.use(case[0], rules)
		strike.k.reset()
		strike.apart(12000)
		for i: int in 60:
			strike.k.hold(case[1] if i == 0 else 0, dummy.word(strike.k.state, rules))
		var kinds: Array = strike.k.events.map(func(e: Dictionary) -> String: return e.kind)
		t.ok(kinds.has(case[2]), "a %s dummy gives %s" % [case[0], case[2]])


func _menu(t: Check, game: PracticeMatch) -> void:
	game.open_controls()
	t.ok(game.menu != null and game.controls == null, "Start opens the practice menu")
	t.ok(game._is_waiting(), "and the fight waits")
	game._on_chosen("dummy", 1)
	t.equal(game.dummy.kind, "block", "right changes the dummy")
	game._on_chosen("dummy", -1)
	game._on_chosen("dummy", -1)
	t.equal(game.dummy.kind, "hard", "left goes round to the computer")
	for id: String in ["inputs", "combo", "recovery"]:
		game._on_chosen(id, 0)
		t.ok(not game.show[id], id + " can be hidden")
	game._on_chosen("shapes", 0)
	t.ok(game.view.debug.visible, "hit shapes can be shown")
	game._on_chosen("record", 0)
	t.ok(game.menu == null and game.recorder.state == Recorder.RECORDING, "recording from the menu")
	game.toggle_record()
	game.open_controls()
	game._on_chosen("controls", 0)
	t.ok(game.menu == null and game.controls != null, "the menu leads to the controls")
	game.close_controls()


# A dummy against one move. Returns the kinds of contact it met, in order.
func _meet(kind: String, names: Array, rules: Dictionary) -> Array:
	var dummy := Dummy.new()
	dummy.use(kind, rules)
	var met: Array = []
	var strike := Strike.new()
	strike.moves = strike.k.rules.fighters[0].moves
	for name: String in names:
		strike.k.reset()
		strike.k.fighter(0).energy = 300
		if strike.moves[name].direction == "run":
			strike.k.hold(R, 0, 20)
		strike.apart(14000)
		strike.k.hold(strike.press(name), dummy.word(strike.k.state, rules))
		for i: int in 60:
			strike.k.hold(0, dummy.word(strike.k.state, rules))
		for event: Dictionary in strike.k.events:
			if event.who == 0 and event.kind in ["hit", "block"]:
				met.append(event.kind)
	return met


func _dummies(t: Check) -> void:
	var strike := Strike.new()
	var rules: Dictionary = strike.k.rules
	var grounded: Array = rules.fighters[0].by_input.values().filter(func(n: String) -> bool: return rules.fighters[0].moves[n].direction != "air")
	_dummy_defense(t, rules)
	var unmet: Array = grounded.filter(func(name: String) -> bool:
			var met_by: Array = _meet("block", [name], rules)
			return met_by.is_empty() or met_by.has("hit"))
	t.ok(grounded.size() >= 15 and unmet.is_empty(), "a blocking dummy blocks every move: %s" % [unmet])
	t.ok(_meet("stand", ["First Wind"], rules) == ["hit"], "a standing one does not")
	var met: Array = _meet("after_hit", ["Straight Cut"], rules)
	t.equal(met, ["hit"], "the first hit lands on a dummy that waits for one")
	var dummy := Dummy.new()
	dummy.use("after_hit", rules)
	strike.k.reset()
	strike.apart(14000)
	for i: int in 100:
		if i == 50:
			strike.apart(14000)
		strike.k.hold(H if i in [0, 50] else 0, dummy.word(strike.k.state, rules))
	var kinds: Array = strike.k.events.filter(func(e: Dictionary) -> bool:
			return e.kind in ["hit", "block"]).map(func(e: Dictionary) -> String: return e.kind)
	t.ok(kinds.size() > 1 and kinds[0] == "hit" and kinds[1] == "block",
			"then it blocks: %s" % [kinds])
	var went: Array[int] = []
	for case: Array in [["duck", "duck"], ["jump", "air"], ["step_up", "step"], ["step_down", "step"]]:
		dummy.use(case[0], rules)
		strike.k.reset()
		var seen: bool = false
		var from: int = strike.k.fighter(1).z
		var sideways: int = 0
		for i: int in 120:
			strike.k.hold(0, dummy.word(strike.k.state, rules))
			var action: String = strike.k.fighter(1).action
			seen = seen or action == case[1] or (case[1] == "step" and action == "dash")
			# Which way the first sidestep took it.
			if sideways == 0 and i < 45:
				sideways = signi(int(strike.k.fighter(1).z) - from)
		t.ok(seen, "the dummy can %s" % case[0])
		if case[1] == "step":
			went.append(sideways)
	var held: Array = [InputWord.UP, InputWord.DOWN].map(strike.sideways)
	t.ok(went == held and held[0] == -held[1] and held[0] != 0,
			"step up goes up and step down down: %s against %s" % [went, held])
	t.equal(Dummy.KINDS.size(), Dummy.TITLES.size(), "each habit has a name")
	t.equal(InputLog.describe(R | H), "toward + H", "inputs are written in words")


func _recorder_limit(t: Check) -> void:
	var recorder := Recorder.new()
	t.ok(not recorder.play(true), "nothing recorded, nothing to play")
	recorder.record()
	for i: int in 700:
		recorder.add(1)
	t.equal([recorder.frames.size(), recorder.state], [600, Recorder.IDLE], "ten seconds at most")
