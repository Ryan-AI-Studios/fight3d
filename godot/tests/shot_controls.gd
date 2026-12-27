# Draws the controls screen in a window, drives it through the real input route
# and saves pictures. Not a suite. Run Godot with --fullscreen for a full
# 1080p picture, and pass: -- <folder for the pictures>
extends SceneTree

const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const Screen := preload("res://ui/controls_screen.gd")

var _screen: Screen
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


func _send(events: Array) -> void:
	for event: InputEvent in events:
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(index: int) -> void:
	_send([Events.button(index, true), Events.button(index, false)])


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _expect(passed: bool, what: String) -> void:
	print(("ok   " if passed else "FAIL ") + what)
	_failures += 0 if passed else 1


func _save(name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_expect(image.save_png(_folder.path_join(name + ".png")) == OK, "save " + name)
	print("size %s %dx%d" % [name, image.get_width(), image.get_height()])


func _run() -> void:
	_screen = (load("res://ui/controls_screen.tscn") as PackedScene).instantiate() as Screen
	_screen.setup(Hub.new(Events.clean_folder("shot")))
	root.add_child(_screen)
	current_scene = _screen
	await _frames(10)
	# The test window may not have focus, which would rightly silence input.
	_screen.hub.set_focus(true)
	_press(JOY_BUTTON_DPAD_DOWN)
	_press(JOY_BUTTON_DPAD_DOWN)
	_expect(_screen.model.current() == "change:up", "D-pad moves through the real input route")
	_send([Events.button(JOY_BUTTON_X, true), Events.axis(JOY_AXIS_LEFT_X, 1.0)])
	await _frames(3)
	_expect(_screen.view.panel.lamps["horizontal"].get_meta("lit"), "test panel lights in the running scene")
	await _save("controls-standard")
	_send([Events.button(JOY_BUTTON_X, false), Events.axis(JOY_AXIS_LEFT_X, 0.0)])
	for i: int in 4:
		_press(JOY_BUTTON_DPAD_DOWN)
	_press(JOY_BUTTON_A)
	_press(JOY_BUTTON_Y)
	_expect(not _screen.model.dialog.is_empty(), "conflict warning opens")
	await _save("controls-conflict")
	_press(JOY_BUTTON_DPAD_LEFT)
	_press(JOY_BUTTON_A)
	_screen.model.activate("layout:kb_shared")
	_screen.model.activate("player:1")
	_screen.view.refresh()
	await _save("controls-keyboard")
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)
