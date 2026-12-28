# Opens the game at its first screen, uses it with real events and saves
# pictures. Not a suite. Run Godot windowed and pass: -- <folder for the pictures>
extends SceneTree

const Front := preload("res://modes/front.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const ComputerMatch := preload("res://modes/computer_match.gd")
const InputWord := preload("res://sim/input_word.gd")

var _front: Front
var _folder: String
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder for the pictures>")
		quit(1)
		return
	_folder = args[0]
	# A script error stops the run part way and would leave the window open.
	create_timer(180.0).timeout.connect(func() -> void:
		print("Shot failures: timed out")
		quit(1))
	_run()


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _expect(passed: bool, what: String) -> void:
	print(("ok   " if passed else "FAIL ") + what)
	_failures += 0 if passed else 1


func _save(name: String) -> void:
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var error: Error = image.save_png(_folder.path_join(name + ".png"))
	_expect(error == OK, "%s saved, %dx%d" % [name, image.get_width(), image.get_height()])


# The test window may not have the focus, which would rightly silence input.
func _send(event: InputEvent) -> void:
	if _front.running != null:
		_front.running.hub_node.hub.set_focus(true)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(code: Key, ticks: int = 3) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		_send(event)
		await _frames(ticks)


func _button(index: JoyButton, ticks: int = 3) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = index
		event.pressed = pressed
		_send(event)
		await _frames(ticks)


func _hold(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	_send(event)


func _run() -> void:
	await process_frame
	_front = (load("res://modes/front.tscn") as PackedScene).instantiate()
	root.add_child(_front)
	await _frames(10)
	await _save("1-first-screen")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _save("2-choose-a-level")
	await _key(KEY_ENTER)
	_expect(_front.fighters.picking() and _front.running == null, "then your fighter is asked for")
	await _save("2b-your-fighter")
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	await _save("2c-the-computers-fighter")
	await _key(KEY_ENTER)
	var against := _front.running as ComputerMatch
	_expect(against != null and against.level == "normal", "Enter starts a match at Normal")
	if against != null:
		_expect(against.session.rules.fighters[1].name == "Shihou", "against the one chosen")
		against.hub_node.hub.set_focus(true)
		while against.effects.warming:
			await _frames(1)
		await _frames(100)
		await _key(KEY_J, 2)
		# Walk in and cut now and then while the computer fights.
		for i: int in 8:
			_hold(KEY_D, true)
			await _frames(25)
			_hold(KEY_D, false)
			await _key(KEY_U, 4)
			await _frames(20)
			if against.session.state.fighters[0].health < 900 \
					and against.session.state.fighters[1].attack != "":
				break
		await _save("3-against-the-computer")
		var state: Dictionary = against.session.state
		print("health %d against %d" % [state.fighters[0].health, state.fighters[1].health])
		await _key(KEY_ESCAPE)
		_expect(against.menu != null, "Escape opens the pause menu")
		await _save("4-pause-menu")
		# Leaving is asked for twice.
		for i: int in 2:
			if against.menu != null:
				against._on_chosen("first", 0)
		await _frames(5)
	_expect(_front.running == null, "the first screen is back")
	_front.choose("practice")
	for i: int in 2:
		_front.choose("itsuki")
	var practice := _front.running as PracticeMatch
	_expect(practice != null, "practice starts with the two chosen")
	# Nothing more can be pictured without it, and waiting would not end.
	if practice == null:
		print("Shot failures: %d" % _failures)
		quit(1)
		return
	await _frames(5)
	while practice.effects.warming:
		await _frames(1)
	await _key(KEY_J)
	await _button(JOY_BUTTON_START)
	_expect(practice.menu != null, "Start opens the practice menu")
	await _save("5-practice-menu")
	await _button(JOY_BUTTON_B)
	_expect(practice.menu == null, "B closes it")
	_expect(practice.session.state.fighters[0].attack == "", "and does not kick")
	await _key(KEY_2)
	_hold(KEY_A, true)
	await _frames(40)
	_hold(KEY_A, false)
	await _frames(20)
	await _key(KEY_U, 2)
	await _frames(12)
	await _save("6-recording")
	await _key(KEY_2)
	_expect(practice.recorder.frames.size() > 60
			and practice.recorder.frames.has(InputWord.RIGHT), "the recording is kept")
	await _key(KEY_1)
	await _key(KEY_3)
	await _button(JOY_BUTTON_START)
	practice._on_chosen("shapes", 0)
	await _button(JOY_BUTTON_START)
	_hold(KEY_D, true)
	await _frames(30)
	_hold(KEY_D, false)
	await _key(KEY_U, 2)
	await _frames(20)
	await _save("7-playing-back")
	await _button(JOY_BUTTON_BACK)
	_expect(practice.session.state.fighters[0].x == -15000, "View resets")
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)
