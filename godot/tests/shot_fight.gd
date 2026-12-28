# Plays the versus scene with scripted inputs in a window and saves pictures.
# Not a suite. Run Godot windowed and pass: -- <folder for the pictures>
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const G: int = InputWord.GUARD
const R: int = InputWord.RIGHT
const L: int = InputWord.LEFT
const D: int = InputWord.DOWN

var _scene: Node
var _folder: String
var _failures: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder for the pictures>")
		quit(1)
		return
	_folder = args[0]
	_run()


# Starts over with the fighters a chosen distance apart, in meters.
func _reset(apart: float) -> void:
	if _scene != null:
		_scene.queue_free()
		await process_frame
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	# Past the opening, so that presses count.
	_scene.session.state.phase = "fight"
	_scene.set_physics_process(false)
	# The match is covered until the effects are warmed up.
	while _scene.effects.warming:
		await process_frame
	var half: int = roundi(apart * 5000.0)
	_scene.session.state.fighters[0].x = -half
	_scene.session.state.fighters[1].x = half


func _play(first: int, second: int = 0, ticks: int = 1) -> void:
	for i: int in ticks:
		_scene.step([first, second])


func _save(name: String) -> void:
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var error: Error = image.save_png(_folder.path_join(name + ".png"))
	if error != OK:
		_expect(false, "%s is saved: %s" % [name, error_string(error)])
		return
	print("saved %s %dx%d" % [name, image.get_width(), image.get_height()])


func _run() -> void:
	# The tree is not ready to add to during _initialize.
	await process_frame
	# Wind-ups: a high horizontal against a low horizontal, then two verticals.
	await _reset(2.4)
	_play(H, D | H)
	_play(0, 0, 8)
	await _save("1-windup-high-and-low")
	await _reset(2.4)
	_play(V, D | V)
	_play(0, 0, 10)
	await _save("2-windup-vertical-mid-and-low")
	await _reset(2.0)
	_play(L | H, L | K)
	_play(0, 0, 10)
	await _save("3-windup-mid-horizontal-and-kick")
	await _reset(1.7)
	_play(H)
	_play(0, 0, 13)
	await _save("4-hit")
	await _reset(1.7)
	_play(V, G)
	_play(0, G, 17)
	await _save("5-block")
	await _reset(1.7)
	_play(L | V)
	_play(0, 0, 40)
	await _save("6-launch")
	await _reset(1.7)
	_play(D | V)
	_play(0, 0, 70)
	await _save("7-knockdown")
	await _reset(1.8)
	_scene.view.debug.visible = true
	_play(H)
	_play(0, 0, 13)
	await _save("8-debug-shapes")
	_play(0, 0, 40)
	await _save("9-debug-advantage")
	# Player 2 rolls aside after the knockdown, seen halfway round.
	await _reset(1.7)
	_play(D | V)
	_play(0, 0, 70)
	_play(0, InputWord.UP)
	_play(0, 0, 7)
	await _save("11-roll")
	# Both damaged: what is left of each bar sits beside the clock.
	await _reset(1.7)
	_scene.session.state.fighters[0].health = 600
	_scene.session.state.fighters[1].health = 300
	_play(0)
	await _save("12-health-bars")
	# The rising cut's wind-up, turning and then held.
	await _reset(2.4)
	_play(L | V)
	_play(0, 0, 4)
	await _save("13-rising-windup-turning")
	_play(0, 0, 8)
	await _save("14-rising-windup-held")
	await _menu_and_back()
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)


# Opens and closes the controls with real events in a running scene.
func _key(code: Key, pressed: bool) -> void:
	# Another window may take the focus at any point in the run.
	_scene.hub_node.hub.set_focus(true)
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _button(index: JoyButton, pressed: bool) -> void:
	_scene.hub_node.hub.set_focus(true)
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame
		await process_frame


func _expect(passed: bool, what: String) -> void:
	print(("ok   " if passed else "FAIL ") + what)
	_failures += 0 if passed else 1


func _menu_and_back() -> void:
	await _reset(1.8)
	_scene.set_physics_process(true)
	# The test window may not have focus, which would rightly silence input.
	_scene.hub_node.hub.set_focus(true)
	_button(JOY_BUTTON_A, true)
	await _frames(10)
	_expect(_scene.session.state.fighters[0].attack == "", "the press that joins does not attack")
	_button(JOY_BUTTON_A, false)
	await _frames(40)
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(3)
	_expect(_scene.controls != null, "Escape opens the controls")
	await _save("10-controls-over-fight")
	var tick: int = _scene.session.state.tick
	await _frames(5)
	_expect(_scene.session.state.tick == tick, "the fight waits")
	_key(KEY_ESCAPE, true)
	_key(KEY_ESCAPE, false)
	await _frames(5)
	_expect(_scene.controls == null and _scene.session.state.tick > tick,
			"Escape closes them, they stay closed and the fight goes on")
	_button(JOY_BUTTON_START, true)
	_button(JOY_BUTTON_START, false)
	await _frames(3)
	_expect(_scene.controls != null, "Start opens them")
	# B goes back, and is also Kick: it must not kick on the way out.
	_button(JOY_BUTTON_B, true)
	await _frames(5)
	_expect(_scene.controls == null, "B closes them")
	_expect(_scene.session.state.fighters[0].attack == "", "and does not kick while held")
	_button(JOY_BUTTON_B, false)
	await _frames(3)
	_button(JOY_BUTTON_B, true)
	await _frames(2)
	_expect(_scene.session.state.fighters[0].attack == "Heel", "a new press does")
	_button(JOY_BUTTON_B, false)
