# The first screen and the one player flow: who plays, rounds against the
# computer, and the ways back.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const ComputerMatch := preload("res://modes/computer_match.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const Replay := preload("res://session/replay.gd")
const StateHash := preload("res://session/state_hash.gd")
const Router := preload("res://input/router.gd")


func run(t: Check) -> void:
	await _first_screen(t)
	await _against_the_computer(t)
	await _leaving(t)


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _front() -> Front:
	var front := Front.new()
	_tree().root.add_child(front)
	return front


static func _done(front: Front) -> void:
	_tree().root.remove_child(front)
	front.queue_free()


static func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event


func _first_screen(t: Check) -> void:
	var front := _front()
	t.equal(Front.MAIN.map(func(item: Array) -> String: return item[1]),
			["Two Players", "Against the Computer", "Free Practice", "Sound", "Quit"], "the choices")
	t.equal(front.menu.current(), "two", "the first is marked")
	front._unhandled_input(_key(KEY_DOWN))
	front._unhandled_input(_key(KEY_ENTER))
	t.equal(front.menu.current(), "normal", "the computer asks which, starting at Normal")
	front._unhandled_input(_key(KEY_ESCAPE))
	t.ok(front.running == null and front.menu.current() == "computer", "Escape goes back")
	front._unhandled_input(Events.button(JOY_BUTTON_A, true))
	front._unhandled_input(Events.button(JOY_BUTTON_DPAD_DOWN, true))
	front._unhandled_input(Events.button(JOY_BUTTON_A, true, 3))
	var game := front.running as ComputerMatch
	t.ok(game != null and game.level == "hard", "a controller can choose it all")
	if game != null:
		var router: Router = game.hub_node.hub.router
		t.equal(router.devices, [3, Router.NONE] as Array[int], "who chose is player 1")
		t.ok(not game.hub_node.hub.joining, "and no one else is waited for")
		t.ok(not game._is_waiting(), "so the match starts")
		game.hub_node.hub.handle(Events.button(JOY_BUTTON_A, true, 1))
		t.equal(router.devices[1], Router.NONE, "a second controller does not join")
	front.back()
	t.ok(front.running == null, "back on the first screen")
	front.choose("practice")
	var practice := front.running as PracticeMatch
	t.ok(practice != null and practice._is_waiting(), "started without a press, it waits for one")
	if practice != null:
		practice.hub_node.hub.handle(_key(KEY_J))
		t.equal(practice.hub_node.hub.router.devices[0], Router.KEYBOARD, "the first press is player 1")
		t.equal(practice.hub_node.hub.router.layout_for(0), "kb_solo", "with the whole keyboard")
		t.ok(not practice._is_waiting(), "and then it runs")
	front.back()
	front.start("two")
	t.ok(front.running != null and not front.running.solo, "two players join as before")
	_done(front)
	await _tree().process_frame


func _against_the_computer(t: Check) -> void:
	var front := _front()
	var game := ComputerMatch.new()
	game.seed_value = 5
	game.level = "normal"
	_tree().root.add_child(game)
	game.set_physics_process(false)
	game.join_first(_key(KEY_ENTER))
	var start: Dictionary = game.session.start
	var lost: bool = false
	for i: int in 3700:
		game.step(game._words())
		if game.banner.text != "":
			lost = true
			break
	t.ok(lost, "a player who does nothing sees the round end")
	t.equal(game.banner.text, "The computer wins the round", "lost to the computer")
	var session: RefCounted = game.session
	var replayed: Dictionary = Replay.play(session.rules, start, session.confirmed_inputs)
	t.equal(StateHash.of(replayed), StateHash.of(session.state), "its words replay the round")
	var ended: int = session.state.tick
	for i: int in MatchMode.ROUND_END:
		game.step(game._words())
	t.ok(game.banner.text == "" and game.session.state.fighters[0].health == 1000,
			"then the next round starts whole")
	t.ok(int(game.session.state.tick) > ended, "with the tick still counting")
	_tree().root.remove_child(game)
	game.queue_free()
	_done(front)
	await _tree().process_frame


func _leaving(t: Check) -> void:
	var front := _front()
	for mode: String in ["two", "computer"]:
		front.start(mode, "easy", _key(KEY_ENTER))
		var game: MatchMode = front.running
		game.open_controls()
		var rows: Array = game.controls.model.rows()
		t.ok((rows.back() as Array).has("menu"), "the controls offer the first screen")
		t.equal(game.controls.view.buttons["menu"].text, "First screen", "by name")
		game.controls.model.activate("done")
		t.ok(front.running == game and game.controls == null, "Done goes on with the match")
		game.open_controls()
		game.controls.model.activate("menu")
		await _tree().process_frame
		t.ok(front.running == null, mode + " can be left for the first screen")
	_done(front)
	await _tree().process_frame
