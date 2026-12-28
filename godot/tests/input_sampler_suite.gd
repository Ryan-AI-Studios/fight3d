# Timing, sticks, triggers, two players, focus and controllers coming and going.
extends RefCounted

const Bits := preload("res://input/bits.gd")
const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const HubNode := preload("res://input/hub_node.gd")
const Labels := preload("res://input/labels.gd")
const Stick := preload("res://input/stick.gd")

var _folder: String


func run(t: Check) -> void:
	_folder = Events.clean_folder("sampler")
	_short_presses(t)
	_chords(t)
	_triggers(t)
	_sticks(t)
	_directions(t)
	_players(t)
	_devices(t)
	_labels(t)
	_node(t)


func _hub(first: int = 0, second: int = -2) -> Hub:
	var hub := Hub.new(_folder)
	hub.router.devices.assign([first, second])
	return hub


func _send(hub: Hub, events: Array) -> void:
	for event: InputEvent in events:
		hub.handle(event)


# The first player's word after these events.
func _word(hub: Hub, events: Array) -> int:
	_send(hub, events)
	return hub.sample()[0]


func _short_presses(t: Check) -> void:
	var hub := _hub()
	var tap: Array = [Events.button(JOY_BUTTON_X, true), Events.button(JOY_BUTTON_X, false)]
	t.equal(_word(hub, tap), Bits.HORIZONTAL, "tap shorter than a tick counts")
	t.equal(_word(hub, []), 0, "and for one tick only")
	t.equal(_word(hub, [Events.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0), Events.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)]),
			Bits.GUARD, "short trigger pull")
	t.equal(_word(hub, []), 0, "trigger gone")
	t.equal(_word(hub, [Events.axis(JOY_AXIS_LEFT_X, -0.9), Events.axis(JOY_AXIS_LEFT_X, 0.0)]),
			Bits.LEFT, "short stick flick")
	t.equal(_word(hub, []), 0, "flick gone")
	var keys := _hub(-1)
	t.equal(_word(keys, [Events.key(KEY_U, true), Events.key(KEY_U, false)]), Bits.HORIZONTAL, "short key tap")
	var echo := Events.key(KEY_U, true)
	echo.echo = true
	t.equal(_word(keys, [echo]), 0, "key repeat is not a press")


func _chords(t: Check) -> void:
	for gap: int in range(0, 7):
		var hub := _hub()
		# No preset pairs two buttons now, so this player does.
		hub.profiles[0].layouts["pad"]["ultimate"] = [["btn:9", "btn:10"]]
		hub.profiles[0].layouts["pad"]["energy"] = [["btn:4"]]
		_send(hub, [Events.button(JOY_BUTTON_LEFT_SHOULDER, true)])
		for i: int in gap:
			t.equal(hub.sample()[0], 0, "one Ultimate button does nothing")
		var word: int = _word(hub, [Events.button(JOY_BUTTON_RIGHT_SHOULDER, true)])
		t.equal(word, Bits.ULTIMATE if gap <= 4 else 0, "Ultimate with a gap of %d ticks" % gap)
		t.equal(hub.sample()[0], word, "held as long as both are")
		t.equal(_word(hub, [Events.button(JOY_BUTTON_LEFT_SHOULDER, false)]), 0, "ends with either")


func _triggers(t: Check) -> void:
	var hub := _hub()
	var guard := func(value: float) -> int:
		return _word(hub, [Events.axis(JOY_AXIS_TRIGGER_RIGHT, value)])
	t.equal(guard.call(0.34), 0, "below the press point")
	t.equal(guard.call(0.35), Bits.GUARD, "press at 35%")
	t.equal(guard.call(0.25), Bits.GUARD, "still held at 25%")
	t.equal(guard.call(0.30), Bits.GUARD, "still held on the way back")
	t.equal(guard.call(0.24), 0, "release below 25%")
	t.equal(guard.call(0.30), 0, "not pressed again below 35%")


func _at(degrees: float, length: float = 1.0) -> Vector2:
	return Vector2.from_angle(deg_to_rad(degrees)) * length


func _sticks(t: Check) -> void:
	t.equal(Stick.slice(Vector2(0.249, 0), -1), -1, "inside the dead zone")
	t.equal(Stick.slice(Vector2(0.25, 0), -1), 0, "at the dead zone edge")
	t.equal(Stick.slice(Vector2(0.23, 0), 0), 0, "a held direction survives just inside")
	t.equal(Stick.slice(Vector2(0.21, 0), 0), -1, "and releases below 22%")
	for sector: int in 8:
		for offset: float in [-22.0, 0.0, 22.0]:
			t.equal(Stick.slice(_at(sector * 45.0 + offset), -1), sector, "slice %d at %d" % [sector, offset])
	t.equal(Stick.slice(_at(23.0), -1), 1, "past the edge is diagonal")
	t.equal(Stick.slice(_at(28.0), 0), 0, "held cardinal keeps past its edge")
	t.equal(Stick.slice(_at(29.0), 0), 1, "until well past it")
	# A diagonal wobbling across its edge does not flicker.
	var hub := _hub()
	var push := func(degrees: float) -> int:
		var to: Vector2 = _at(degrees)
		return _word(hub, [Events.axis(JOY_AXIS_LEFT_X, to.x), Events.axis(JOY_AXIS_LEFT_Y, to.y)])
	var diagonal: int = Bits.DOWN | Bits.RIGHT
	t.equal(push.call(45.0), diagonal, "diagonal")
	for degrees: float in [23.0, 20.0, 24.0, 18.0, 67.0, 70.0, 66.0]:
		t.equal(push.call(degrees), diagonal, "diagonal held at %d" % degrees)
	t.equal(push.call(10.0), Bits.RIGHT, "clearly right")
	t.equal(push.call(25.0), Bits.RIGHT, "cardinal held too")
	t.equal(_word(hub, [Events.axis(JOY_AXIS_LEFT_X, 0.0), Events.axis(JOY_AXIS_LEFT_Y, 0.0)]), 0, "centre")
	t.equal(_word(hub, [Events.axis(JOY_AXIS_RIGHT_Y, -1.0)]), Bits.UP, "right stick also moves")


func _directions(t: Check) -> void:
	var hub := _hub()
	t.equal(_word(hub, [Events.button(JOY_BUTTON_DPAD_LEFT, true), Events.button(JOY_BUTTON_DPAD_UP, true)]),
			Bits.LEFT | Bits.UP, "D-pad diagonal")
	t.equal(_word(hub, [Events.button(JOY_BUTTON_DPAD_RIGHT, true)]), Bits.UP, "left and right cancel")
	t.equal(_word(hub, [Events.button(JOY_BUTTON_DPAD_DOWN, true)]), 0, "up and down cancel")
	# A macro: one button for Guard and toward.
	var macro := _hub(0, 1)
	for slot: int in 2:
		macro.profiles[slot].assign("pad", "guard", ["btn:4"], false, false)
		macro.profiles[slot].assign("pad", "toward", ["btn:4"], true, false)
	_send(macro, [Events.button(4, true, 0), Events.button(4, true, 1), Events.axis(JOY_AXIS_LEFT_X, -1.0, 0)])
	t.equal(macro.sample(), [Bits.GUARD | Bits.RIGHT, Bits.GUARD | Bits.LEFT] as Array[int],
			"toward follows the side and beats the stick")
	t.equal(macro.sample([false, true]), [Bits.GUARD | Bits.LEFT, Bits.GUARD | Bits.RIGHT] as Array[int],
			"sides swapped")


func _players(t: Check) -> void:
	# Keys and the first controller both report device 0.
	var mixed := _hub(0, -1)
	_send(mixed, [Events.button(JOY_BUTTON_X, true, 0)])
	t.equal(mixed.sample(), [Bits.HORIZONTAL, 0] as Array[int], "a pad does not move the keyboard player")
	_send(mixed, [Events.button(JOY_BUTTON_X, false, 0), Events.key(KEY_I, true)])
	t.equal(mixed.sample(), [0, Bits.VERTICAL] as Array[int], "keys do not move the pad player")
	var pads := _hub(2, 5)
	_send(pads, [Events.button(JOY_BUTTON_X, true, 2), Events.button(JOY_BUTTON_Y, true, 5),
			Events.button(JOY_BUTTON_B, true, 7)])
	t.equal(pads.sample(), [Bits.HORIZONTAL, Bits.VERTICAL] as Array[int], "two pads stay apart")
	var shared := _hub(-1, -1)
	_send(shared, [Events.key(KEY_R, true), Events.key(KEY_KP_5, true), Events.key(KEY_W, true),
			Events.key(KEY_LEFT, true)])
	t.equal(shared.sample(), [Bits.HORIZONTAL | Bits.UP, Bits.VERTICAL | Bits.LEFT] as Array[int],
			"two players on one keyboard stay apart")


func _devices(t: Check) -> void:
	var hub := Hub.new(_folder)
	var lost: Array[int] = []
	hub.router.device_lost.connect(func(slot: int) -> void: lost.append(slot))
	t.equal(_word(hub, [Events.button(JOY_BUTTON_X, true, 4)]), 0, "nobody joined yet")
	t.equal(hub.router.devices, [-2, -2] as Array[int], "no join unless joining is open")
	hub.joining = true
	_send(hub, [Events.button(JOY_BUTTON_START, true, 4), Events.key(KEY_ESCAPE, true)])
	t.equal(hub.router.devices, [-2, -2] as Array[int], "Start and Escape do not join")
	_send(hub, [Events.button(JOY_BUTTON_A, true, 4), Events.button(JOY_BUTTON_A, true, 4)])
	t.equal(hub.router.devices, [4, -2] as Array[int], "first press joins player 1, once")
	_send(hub, [Events.button(JOY_BUTTON_A, true, 1)])
	t.equal(hub.router.devices, [4, 1] as Array[int], "second device is player 2")
	hub.joining = false
	_send(hub, [Events.button(JOY_BUTTON_A, false, 4), Events.button(JOY_BUTTON_A, false, 1),
			Events.button(JOY_BUTTON_X, false, 4)])
	hub.sample()
	_send(hub, [Events.button(JOY_BUTTON_X, true, 4)])
	t.equal(hub.sample()[0], Bits.HORIZONTAL, "joined pad plays")
	hub.connection_changed(4, false)
	t.equal(lost, [0] as Array[int], "a lost controller asks for a pause")
	t.equal(hub.sample()[0], 0, "and lets go of everything")
	_send(hub, [Events.button(JOY_BUTTON_A, true, 1)])
	t.equal(hub.router.devices, [-2, 1] as Array[int], "the other player's pad cannot take the place")
	_send(hub, [Events.button(JOY_BUTTON_A, true, 9)])
	t.equal(hub.router.devices, [9, 1] as Array[int], "rejoin with another controller")
	hub.connection_changed(1, false)
	_send(hub, [Events.button(JOY_BUTTON_A, true, 1)])
	t.equal(hub.router.devices, [9, 1] as Array[int], "rejoin with the same controller")
	t.equal(lost, [0, 1] as Array[int], "each loss reported")
	hub.connection_changed(1, false)
	_send(hub, [Events.key(KEY_UP, true)])
	t.equal(hub.router.devices, [9, -2] as Array[int], "a movement key does not rejoin")
	_send(hub, [Events.key(KEY_ENTER, true)])
	t.equal(hub.router.devices, [9, -1] as Array[int], "rejoin on the keyboard with Enter")
	_keyboard_join(t)
	_focus(t)


func _keyboard_join(t: Check) -> void:
	var hub := Hub.new(_folder)
	hub.joining = true
	_send(hub, [Events.key(KEY_SPACE, true)])
	t.equal(hub.router.devices, [-1, -2] as Array[int], "any key joins")
	t.equal(hub.router.layout_for(0), "kb_solo", "one player layout")
	_send(hub, [Events.key(KEY_W, true), Events.key(KEY_J, true)])
	t.equal(hub.router.devices, [-1, -2] as Array[int], "player 1's keys do not add player 2")
	_send(hub, [Events.key(KEY_KP_1, true)])
	t.equal(hub.router.devices, [-1, -1] as Array[int], "a key from the right half adds player 2")
	t.equal(hub.router.layout_for(0), "kb_shared", "player 1 switches to the shared layout")
	t.equal(hub.router.layout_for(1), "kb_shared", "player 2 uses it too")


func _focus(t: Check) -> void:
	var hub := _hub()
	_send(hub, [Events.button(JOY_BUTTON_X, true), Events.axis(JOY_AXIS_LEFT_X, 1.0)])
	t.equal(hub.sample()[0], Bits.HORIZONTAL | Bits.RIGHT, "held")
	hub.set_focus(false)
	t.equal(hub.sample()[0], 0, "losing focus lets go")
	_send(hub, [Events.button(JOY_BUTTON_Y, true)])
	t.equal(hub.sample()[0], 0, "no input from an unfocused window")
	hub.set_focus(true)
	t.equal(hub.sample()[0], 0, "nothing stuck on return")
	t.equal(_word(hub, [Events.button(JOY_BUTTON_Y, true)]), Bits.VERTICAL, "input again")


func _labels(t: Check) -> void:
	t.equal(Labels.style_for("Xbox Series X Controller"), "xbox", "Xbox name")
	t.equal(Labels.style_for("PS5 Controller"), "playstation", "PlayStation name")
	t.equal(Labels.style_for("Nintendo Switch Pro Controller"), "nintendo", "Nintendo name")
	t.equal(Labels.text("btn:0", "xbox"), "A", "bottom button on Xbox")
	t.equal(Labels.text("btn:0", "playstation"), "Cross", "bottom button on PlayStation")
	t.equal(Labels.text("btn:0", "nintendo"), "B", "bottom button on Nintendo")
	t.equal(Labels.text("trig:5", "nintendo"), "ZR", "right trigger on Nintendo")
	t.equal(Labels.text("key:%d" % KEY_KP_4, "xbox"), "Num 4", "number pad key")


func _node(t: Check) -> void:
	var node := HubNode.new()
	node.hub = _hub()
	node._input(Events.button(JOY_BUTTON_X, true))
	t.equal(node.hub.sample()[0], Bits.HORIZONTAL, "the scene node forwards events")
	node._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.ok(not node.hub.sampler.focused, "and focus loss")
	node.free()
