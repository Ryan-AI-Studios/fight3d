# Triggers that rest at half range, and the controller check on the controls
# screen.
extends RefCounted

const Bits := preload("res://input/bits.gd")
const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const HubNode := preload("res://input/hub_node.gd")
const Screen := preload("res://ui/controls_screen.gd")

const LEFT: int = JOY_AXIS_TRIGGER_LEFT
const RIGHT: int = JOY_AXIS_TRIGGER_RIGHT
const HALF: Array[String] = ["0300c6515e040000130b000000000000", "030000005e040000130b000000000000"]
const XINPUT: String = "0300fa675e040000130b000024057801"
# Seen on the older route, but not known to rest at half, so left alone.
const UNPROVEN: String = "030099675e040000130b000000000000"


func run(t: Check) -> void:
	_scale(t)
	_game(t)
	_correct_controllers(t)
	_menu(t)
	_check_panel(t)
	await _fits(t)


func _hub(id: String, windows: bool = true) -> Hub:
	var hub := Hub.new(Events.clean_folder("pads"))
	hub.pads.on_windows = windows
	hub.pads.id_of = func(_device: int) -> String: return id
	hub.pads.name_of = func(_device: int) -> String: return "Test Pad"
	hub.router.devices[0] = 0
	return hub


# The input words of player 1 on the two ticks after these axis values arrive
# through the scene. A press one tick long would show in only the first.
func _words(node: HubNode, values: Array) -> Array[int]:
	for pair: Array in values:
		node._input(Events.axis(pair[0], pair[1]))
	var first: int = node.hub.sample()[0]
	return [first, node.hub.sample()[0]]


func _scale(t: Check) -> void:
	var pads: RefCounted = Hub.Pads.new()
	for case: Array in [[0.0, 0.0], [0.45, 0.0], [0.5, 0.0], [0.55, 0.0], [0.75, 0.5], [1.0, 1.0]]:
		t.ok(is_equal_approx(pads.from_half_range(case[0]), case[1]),
				"half range %.2f reads %.2f" % [case[0], case[1]])


func _game(t: Check) -> void:
	for id: String in HALF:
		var node := HubNode.new()
		node.hub = _hub(id)
		t.equal(_words(node, [[LEFT, 0.5], [RIGHT, 0.5]]), [0, 0],
				"resting triggers press nothing")
		t.equal(_words(node, [[RIGHT, 1.0]]), [Bits.GUARD, Bits.GUARD],
				"the right trigger alone")
		t.equal(_words(node, [[RIGHT, 0.5], [LEFT, 1.0]]), [Bits.THROW, Bits.THROW],
				"the left trigger alone")
		t.equal(_words(node, [[RIGHT, 1.0]]), [Bits.THROW | Bits.GUARD, Bits.THROW | Bits.GUARD],
				"both together")
		t.equal(_words(node, [[LEFT, 0.5], [RIGHT, 0.5]]), [0, 0],
				"both let go")
		node.hub.set_focus(false)
		node._input(Events.axis(RIGHT, 0.9))
		t.equal(node.hub.pads.raw_trigger(0, RIGHT), 0.5, "out of focus nothing is kept")
		node.free()


func _correct_controllers(t: Check) -> void:
	for case: Array in [[XINPUT, true], [UNPROVEN, true], [HALF[0], false]]:
		var hub := _hub(case[0], case[1])
		var event := Events.axis(RIGHT, 0.5)
		t.ok(hub.pads.filter(event) == event and event.axis_value == 0.5, "%s is left alone" % case[0])
	var hub := _hub(HALF[0])
	var event := Events.axis(RIGHT, 0.75)
	var seen := hub.pads.filter(event) as InputEventJoypadMotion
	t.ok(seen != event and event.axis_value == 0.75, "the event passed in is not changed")
	t.ok(is_equal_approx(seen.axis_value, 0.5), "a copy carries the correction")
	var stick := Events.axis(JOY_AXIS_LEFT_X, 0.5)
	t.ok(hub.pads.filter(stick) == stick, "sticks are not touched")


# The controls screen hears the same corrected triggers, so listening for a new
# binding is not ended by a trigger nobody touched.
func _menu(t: Check) -> void:
	var screen := Screen.new()
	screen.setup(_hub(HALF[0]))
	screen.model.activate("change:kick")
	screen.handle(Events.axis(LEFT, 0.5))
	screen.handle(Events.axis(RIGHT, 0.5))
	t.ok(screen.model.capture != null and screen.model.capture.inputs.is_empty(),
			"resting triggers are not heard while rebinding")
	screen.handle(Events.axis(RIGHT, 0.75))
	t.ok(is_equal_approx(screen.hub.sampler.axis(0, RIGHT), 0.5), "corrected once, not twice")
	screen.free()


func _check_panel(t: Check) -> void:
	var screen := Screen.new()
	screen.setup(_hub(HALF[0]))
	var check: VBoxContainer = screen.view.check
	screen.tick()
	t.equal(check.device_name.text, "Test Pad (controller 1)", "the controller's name")
	t.ok(check.route.text.contains("corrected"), "its route")
	t.ok(check.id_line.text.contains(HALF[0]), "its ID")
	t.ok(check.trigger_texts[0].text.contains("no reading yet"), "silence is not shown as 0%")
	screen.handle(Events.axis(LEFT, 0.5))
	screen.handle(Events.axis(RIGHT, 1.0))
	screen.tick()
	t.equal([check.trigger_texts[0].text, check.trigger_texts[1].text],
			["LT: game reads 0%, system sends 50%", "RT: game reads 100%, system sends 100%"],
			"both triggers, before and after correction")
	t.equal([check.bars[0].value, check.bars[1].value], [0.0, 100.0], "and as bars")
	screen.handle(Events.axis(JOY_AXIS_LEFT_X, -1.0))
	screen.handle(Events.axis(JOY_AXIS_RIGHT_Y, 0.5))
	screen.tick()
	t.equal([check.stick_texts[0].text, check.stick_texts[1].text],
			["Left x -100  y 0", "Right x 0  y 50"], "both sticks")
	# In test mode nothing but Start acts, so every button can be tried.
	screen.model.activate("test")
	var numbers: Array = range(JOY_BUTTON_SDL_MAX)
	t.equal(check.lamps.size(), numbers.size(), "a lamp for every button the engine knows")
	for number: int in numbers:
		screen.handle(Events.button(number, true))
		screen.tick()
		t.ok(check.lamps[number].get_meta("lit"), "button %d lights its lamp" % number)
		screen.handle(Events.button(number, false))
		screen.tick()
		t.ok(not check.lamps[number].get_meta("lit"), "and goes out")
		screen.model.testing = true
	screen.free()
	var routes: Array = []
	for id: String in [XINPUT, UNPROVEN]:
		routes.append(_hub(id).pads.route(0))
	t.equal(routes, ["Normal Windows route (XInput).",
			"Older Windows route (DirectInput). Nothing is corrected."], "the routes are named")


# The screen must still fit a 1920 by 1080 window with the check beside it.
func _fits(t: Check) -> void:
	var screen := Screen.new()
	screen.setup(_hub(XINPUT))
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(screen)
	screen.hub.pads.name_of = func(_device: int) -> String: return "A Controller With A Long Name Wireless"
	screen.tick()
	await tree.process_frame
	await tree.process_frame
	var needed: Vector2 = screen.view.get_combined_minimum_size()
	print("Controls screen needs %s" % needed)
	t.ok(needed.x <= 1920.0 and needed.y <= 1080.0, "it fits: %s" % needed)
	screen.free()
