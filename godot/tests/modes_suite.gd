# The first screen and the one player flow: who plays, rounds against the
# computer, and the ways back.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const InputWord := preload("res://sim/input_word.gd")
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
			["Two Players", "Against the Computer", "Free Practice", "Lessons", "Moves", "Sound",
			"Picture", "Quit"], "the choices")
	t.equal(front.menu.current(), "two", "the first is marked")
	front._unhandled_input(_key(KEY_DOWN))
	front._unhandled_input(_key(KEY_ENTER))
	t.equal(front.menu.current(), "normal", "the computer asks which, starting at Normal")
	front._unhandled_input(_key(KEY_ESCAPE))
	t.ok(front.running == null and front.menu.current() == "computer", "Escape goes back")
	front._unhandled_input(Events.button(JOY_BUTTON_A, true))
	front._unhandled_input(Events.button(JOY_BUTTON_DPAD_DOWN, true))
	front._unhandled_input(Events.button(JOY_BUTTON_A, true, 3))
	t.ok(front.running == null and front.menu.current() == "itsuki", "then whose fighter")
	front._unhandled_input(_key(KEY_ESCAPE))
	t.equal(front.menu.current(), "hard", "Back from the first list is the level again")
	front._unhandled_input(Events.button(JOY_BUTTON_A, true, 3))
	front._unhandled_input(Events.button(JOY_BUTTON_A, true, 3))
	front._unhandled_input(_key(KEY_ESCAPE))
	t.equal(front.fighters.side, 0, "Back from the second list is the first")
	front._unhandled_input(Events.button(JOY_BUTTON_A, true, 3))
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
	t.equal(front.menu.current(), "computer", "the first screen keeps its place")
	for button: Node in front.menu._buttons:
		if button.text == "Free Practice":
			button.pressed.emit()
	t.equal(front.fighters.mode, "practice", "a click chooses the mode")
	front._unhandled_input(_key(KEY_ESCAPE))
	t.equal(front.menu.current(), "practice", "and Back returns to it on the first screen")
	front.choose("practice")
	front.choose("shihou")
	front.choose("itsuki")
	var practice := front.running as PracticeMatch
	if practice != null:
		t.equal([practice.session.rules.fighters[0].name, practice.session.rules.fighters[1].name],
				["Shihou", "Itsuki"], "with the two fighters chosen")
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
	t.equal(start.phase, "opening", "a match opens")
	var rounds: Array = [1]
	var resets: int = 0
	for i: int in 12000:
		var was: String = game.session.state.phase
		var words: Array = game._words()
		# Marked while a round closes: the new round must find it gone.
		if was == "closing":
			game.computer._defence._serial = 99
		game.step(words)
		var state: Dictionary = game.session.state
		if state.phase == "opening" and was == "closing":
			rounds.append(state.round)
			resets += int(game.computer._defence._serial == 0 and state.fighters[0].health == 1000)
		if state.phase == "over":
			break
	var session: RefCounted = game.session
	t.equal([session.state.phase, session.state.wins, rounds, resets], ["over", [0, 3], [1, 2, 3], 2],
			"a player who does nothing loses three rounds to the computer")
	t.ok("The computer wins the match" in game.hud.banner_text(), "and is told")
	var replayed: Dictionary = Replay.play(session.rules, start, session.confirmed_inputs)
	t.equal(StateHash.of(replayed), StateHash.of(session.state), "its words replay the match")
	for i: int in 200:
		game.step(game._words())
	t.equal(game.session.state.phase, "over", "the computer starts no rematch")
	game.input_source = func(player: int) -> int: return InputWord.JUMP if player == 0 else 0
	game.step(game._words())
	t.equal([game.session.state.phase, game.session.state.wins], ["opening", [0, 0]],
			"the player's Jump does")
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
		t.ok(game.menu != null and game.controls == null, "Start or Escape opens the pause menu")
		t.equal(game.menu.list.current(), "resume", "with Resume chosen")
		t.ok(game._is_waiting(), "and the match waits")
		game.menu._unhandled_input(_key(KEY_ESCAPE))
		t.ok(game.menu == null, "the same button closes it")
		game.open_controls()
		game._on_chosen("controls", 0)
		var rows: Array = game.controls.model.rows()
		t.ok((rows.back() as Array).has("menu"), "the controls offer the first screen")
		t.equal(game.controls.view.buttons["menu"].text, "Main menu", "by name")
		game.controls.model.activate("done")
		t.ok(front.running == game and game.controls == null, "Done goes on with the match")
		for way: String in ["pause menu", "controls"]:
			game.open_controls()
			if way == "controls":
				game._on_chosen("controls", 0)
				game.controls.model.activate("menu")
			else:
				game._on_chosen("first", 0)
			await _tree().process_frame
			t.ok(front.running == game and game.menu != null, "from the %s it asks once more" % way)
			t.equal(game.menu.list.current(), "resume", "with No chosen")
			game._on_chosen("resume", 0)
			t.ok(front.running == game and game.menu == null, "and No plays on")
		game.open_controls()
		game._on_chosen("sound", 0)
		t.ok(game.menu != null and game.menu.list.current() == "master", "the volumes can be changed")
		game.menu._unhandled_input(_key(KEY_ESCAPE))
		t.ok(game.menu == null and game.controls == null, "Escape leaves the volumes for the match")
		# Sound open, the controller lost and back, then leaving from the controls.
		game.open_controls()
		game._on_chosen("sound", 0)
		game.hub_node.hub.router.lost[0] = true
		game.open_controls()
		game.hub_node.hub.router.lost[0] = false
		game.controls.model.activate("menu")
		await _tree().process_frame
		t.ok(game.menu != null and game.menu.get_script() == game.PauseMenu
				and game.menu.list.current() == "resume", "it still asks properly")
		game.menu._unhandled_input(_key(KEY_ENTER))
		t.ok(front.running == game and game.menu == null, "and the answer is heard")
		# A lost controller: its "Paused" is not hidden, and Start leads to the controls.
		game.open_controls()
		game.hub_node.hub.router.lost[0] = true
		game._process(0.0)
		t.ok(not game.menu.visible and game.pause.visible, "the menu makes way for Paused")
		game.hub_node.hub.router.lost[0] = false
		game._process(0.0)
		t.ok(game.menu.visible and not game.pause.visible, "and comes back")
		game.close_menu()
		game.hub_node.hub.router.lost[0] = true
		game.open_controls()
		t.ok(game.menu == null and game.controls != null, "lost, Start opens the controls")
		game.close_controls()
		game.hub_node.hub.router.lost[0] = false
		# Lost, "Main menu" in the controls leaves at once: nothing could be asked.
		if mode == "computer":
			game.hub_node.hub.router.lost[0] = true
			game.open_controls()
			game.controls.model.activate("menu")
			await _tree().process_frame
			t.ok(front.running == null, "one player can leave with the controller lost")
			front.start(mode, "easy", _key(KEY_ENTER))
			game = front.running
		else:
			game.hub_node.hub.router.lost[1] = true
			game.open_controls()
			game.controls.model.activate("menu")
			await _tree().process_frame
			t.ok(front.running == null, "and two players with one lost")
			front.start(mode, "easy", _key(KEY_ENTER))
			game = front.running
		game.open_controls()
		game._on_chosen("first", 0)
		game._on_chosen("first", 0)
		await _tree().process_frame
		t.ok(front.running == null, mode + " can be left for the first screen")
	_done(front)
	await _tree().process_frame
