# Walks the whole controls screen with a simulated controller and nothing else.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const Bits := preload("res://input/bits.gd")
const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const Presets := preload("res://input/presets.gd")
const Screen := preload("res://ui/controls_screen.gd")

var _screen: Screen
var _closed: int = 0


func run(t: Check) -> void:
	var folder: String = Events.clean_folder("screen")
	var scene := load("res://ui/controls_screen.tscn") as PackedScene
	_screen = scene.instantiate() as Screen
	_screen.setup(Hub.new(folder))
	_screen.closed.connect(func() -> void: _closed += 1)
	_reach_everything(t)
	_choose(t)
	_reassign(t)
	_refusals(t)
	_stick_navigation(t)
	_join_and_test(t)
	_keyboard_and_focus(t)
	_hints(t)
	var reloaded := Hub.new(folder)
	t.equal(reloaded.profiles[1].preset, "arcade", "changes were saved")
	_go(t, "done")
	_press(JOY_BUTTON_A)
	t.equal(_closed, 1, "Done leaves")
	_press(JOY_BUTTON_B)
	t.equal(_closed, 2, "B leaves")
	_screen.free()


func _press(index: int, device: int = 0) -> void:
	_screen.handle(Events.button(index, true, device))
	_screen.handle(Events.button(index, false, device))


# Moves the cursor with the D-pad only.
func _go(t: Check, id: String) -> void:
	var rows: Array = _screen.model.rows()
	for r: int in rows.size():
		var c: int = (rows[r] as Array).find(id)
		if c == -1:
			continue
		for i: int in rows.size():
			if _screen.model.row != r:
				_press(JOY_BUTTON_DPAD_DOWN)
		for i: int in (rows[r] as Array).size():
			if _screen.model.current() != id:
				_press(JOY_BUTTON_DPAD_RIGHT)
	t.equal(_screen.model.current(), id, "reach " + id)


func _choose_button(t: Check, id: String) -> void:
	_go(t, id)
	_press(JOY_BUTTON_A)


func _bound(action: String, player: int = 0, layout: String = "pad") -> Array:
	return _screen.hub.profiles[player].layouts[layout][action]


func _reach_everything(t: Check) -> void:
	var seen: Dictionary = {}
	for line: Array in _screen.model.rows():
		for id: String in line:
			_go(t, id)
			t.ok(_screen.view.buttons[id].get_meta("focused"), "focus shows on " + id)
			seen[id] = true
	t.equal(seen.size(), _screen.view.buttons.size(), "every button is in the cursor's path")


func _choose(t: Check) -> void:
	_choose_button(t, "player:1")
	t.equal(_screen.model.player, 1, "picked player 2")
	for layout: String in ["kb_solo", "kb_shared", "pad"]:
		_choose_button(t, "layout:" + layout)
		t.equal(_screen.model.layout, layout, "picked " + layout)
	for preset: String in Presets.NAMES:
		_choose_button(t, "preset:" + preset)
		t.equal(_screen.hub.profiles[1].preset, preset, "picked " + preset)
	t.equal(_screen.hub.profiles[0].preset, "standard", "player 1 untouched")
	_choose_button(t, "player:0")


# Every action can be changed, added to and reset from the controller.
func _reassign(t: Check) -> void:
	for action: String in Actions.ALL:
		_choose_button(t, "change:" + action)
		t.ok(_screen.model.capture != null, "listening for " + action)
		_press(JOY_BUTTON_LEFT_STICK)
		t.equal(_bound(action), [["btn:7"]], "changed " + action)
		t.equal(_screen.model.current(), "change:" + action, "cursor stays")
		_choose_button(t, "add:" + action)
		_press(JOY_BUTTON_RIGHT_STICK)
		t.equal(_bound(action), [["btn:7"], ["btn:8"]], "added to " + action)
		_choose_button(t, "reset")
		t.ok(not _screen.model.dialog.is_empty(), "reset asks first")
		_choose_button(t, "replace")
		t.ok(not _screen.hub.profiles[0].is_changed(), "reset " + action)
	# Two buttons together, and a trigger.
	_choose_button(t, "change:ultimate")
	_screen.handle(Events.button(7, true))
	_screen.handle(Events.button(8, true))
	_screen.handle(Events.button(7, false))
	_screen.handle(Events.button(8, false))
	t.equal(_bound("ultimate"), [["btn:7", "btn:8"]], "a pair")
	_choose_button(t, "change:kick")
	_screen.handle(Events.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_screen.handle(Events.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	t.ok(not _screen.model.dialog.is_empty(), "a used input warns")
	t.ok((_screen.model.dialog["text"] as String).contains("Guard"), "and names who has it")
	_choose_button(t, "both")
	t.equal(_bound("kick"), [["trig:5"]], "keep both: kick")
	t.equal(_bound("guard"), [["trig:5"]], "keep both: guard")
	t.ok((_screen.view.bindings["kick"] as Label).text.contains("Guard"), "the list keeps warning")


func _refusals(t: Check) -> void:
	_choose_button(t, "change:horizontal")
	_press(JOY_BUTTON_Y)
	_choose_button(t, "move")
	t.equal(_bound("horizontal"), [["btn:2"]], "refused move changes nothing")
	t.ok(_screen.model.message.begins_with("Not allowed"), "and says why")
	_choose_button(t, "change:horizontal")
	_press(JOY_BUTTON_Y)
	_press(JOY_BUTTON_B)
	t.ok(_screen.model.dialog.is_empty(), "B closes the warning")
	t.equal(_bound("horizontal"), [["btn:2"]], "and changes nothing")
	_choose_button(t, "clear:guard")
	t.ok(not _bound("guard").is_empty(), "a required action cannot be cleared")
	_choose_button(t, "change:vertical")
	_press(JOY_BUTTON_START)
	t.ok(_screen.model.capture == null, "Start stops listening")
	_choose_button(t, "change:vertical")
	for i: int in 360:
		_screen.tick()
	t.ok(_screen.model.capture == null, "listening times out")
	t.equal(_bound("vertical"), [["btn:3"]], "unchanged")


func _stick_navigation(t: Check) -> void:
	_go(t, "player:0")
	var row: int = _screen.model.row
	for value: float in [0.7, 0.9, 0.5]:
		_screen.handle(Events.axis(JOY_AXIS_LEFT_Y, value))
	t.equal(_screen.model.row, row + 1, "one push moves one step")
	_screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.0))
	# A stick still held from the menu is not read as the new input.
	_go(t, "add:energy")
	_screen.handle(Events.axis(JOY_AXIS_LEFT_X, -0.7))
	t.equal(_screen.model.current(), "change:energy", "stick moves left")
	_press(JOY_BUTTON_A)
	_screen.handle(Events.axis(JOY_AXIS_LEFT_X, -0.9))
	t.ok(_screen.model.capture != null, "held stick ignored")
	_screen.handle(Events.axis(JOY_AXIS_LEFT_X, 0.0))
	_screen.handle(Events.axis(JOY_AXIS_LEFT_X, -0.9))
	_screen.handle(Events.axis(JOY_AXIS_LEFT_X, 0.0))
	t.ok(_screen.model.capture == null and not _screen.model.dialog.is_empty(), "a fresh push is read")
	_press(JOY_BUTTON_B)


func _join_and_test(t: Check) -> void:
	_choose_button(t, "join")
	t.ok(_screen.hub.joining, "waiting for players")
	_press(JOY_BUTTON_A, 2)
	_press(JOY_BUTTON_B, 3)
	t.equal(_screen.hub.router.devices, [2, 3] as Array[int], "both joined")
	t.ok(not _screen.hub.joining, "and the screen is usable again")
	t.equal(_closed, 0, "the joining B press did not leave the screen")
	_choose_button(t, "player:1")
	_choose_button(t, "preset:arcade")
	if not _screen.model.dialog.is_empty():
		_choose_button(t, "replace")
	_choose_button(t, "test")
	var cursor: String = _screen.model.current()
	_screen.tick()
	_screen.handle(Events.button(JOY_BUTTON_A, true, 3))
	_screen.handle(Events.button(JOY_BUTTON_DPAD_UP, true, 3))
	_screen.handle(Events.button(JOY_BUTTON_X, true, 2))
	_screen.tick()
	t.equal(_screen.model.current(), cursor, "test mode keeps the cursor still")
	t.ok(_lit("guard") and _lit("up"), "player 2's presses light")
	t.ok(not _lit("horizontal"), "player 1's do not")
	_screen.handle(Events.button(JOY_BUTTON_A, false, 3))
	_screen.handle(Events.button(JOY_BUTTON_DPAD_UP, false, 3))
	for i: int in 20:
		_screen.tick()
	t.ok(not _lit("guard") and not _lit("up"), "lamps go out")
	for button: int in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_BACK,
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_LEFT_SHOULDER]:
		_press(button, 2)
		t.ok(_screen.model.testing, "button %d does not leave test mode" % button)
	t.ok(not _screen.view.check.lamps[JOY_BUTTON_PADDLE1].visible, "a rare button is not shown")
	_screen.handle(Events.button(JOY_BUTTON_PADDLE1, true, 3))
	_screen.tick()
	_screen.handle(Events.button(JOY_BUTTON_PADDLE1, false, 3))
	for i: int in 3:
		_screen.tick()
	t.ok(_screen.view.check.lamps[JOY_BUTTON_PADDLE1].visible, "until it has been pressed")
	_press(JOY_BUTTON_START)
	t.ok(not _screen.model.testing, "Start leaves test mode")
	var nobody := Hub.new(Events.clean_folder("screen-none"))
	_screen.view.check.update(nobody, 0)
	t.ok(not _screen.view.check.bars[0].visible and not _screen.view.check.trigger_texts[1].visible,
			"without a controller there is nothing to squeeze")
	_screen.hub.connection_changed(3, false)
	t.ok(_screen.model.message.contains("disconnected"), "a lost controller is announced")
	_press(JOY_BUTTON_A, 5)
	t.equal(_screen.hub.router.devices, [2, 5] as Array[int], "rejoined")
	t.ok(not _screen.model.testing and _screen.model.capture == null, "the rejoin press chose nothing")
	_screen.hub.router.devices = [_screen.hub.router.KEYBOARD, 5]
	_screen.hub.connection_changed(5, false)
	t.ok(_screen.model.message.contains("share the keyboard")
			and not _screen.model.message.contains("Enter for"),
			"beside a keyboard player the joining keys are named, not Enter")
	_screen.hub.router.leave_all()


func _type(code: int) -> void:
	_screen.handle(Events.key(code, true))
	_screen.handle(Events.key(code, false))


# The same screen from a keyboard alone, and what losing focus does to it.
func _keyboard_and_focus(t: Check) -> void:
	_screen.model.row = 0
	_screen.model.col = 0
	_type(KEY_ENTER)
	_type(KEY_RIGHT)
	_type(KEY_RIGHT)
	_type(KEY_RIGHT)
	_type(KEY_ENTER)
	t.equal(_screen.model.layout, "kb_solo", "keyboard picks a list")
	_type(KEY_DOWN)
	_type(KEY_DOWN)
	for i: int in 4:
		_type(KEY_DOWN)
	_type(KEY_LEFT)
	_type(KEY_LEFT)
	var target: String = _screen.model.current()
	t.equal(target, "change:horizontal", "keyboard reaches a row")
	_type(KEY_SPACE)
	_press(JOY_BUTTON_X)
	t.ok(_screen.model.capture != null, "a controller button is not a key")
	_type(KEY_M)
	t.equal(_bound("horizontal", 0, "kb_solo"), [["key:%d" % KEY_M]], "key assigned")
	_type(KEY_ENTER)
	_type(KEY_ESCAPE)
	t.ok(_screen.model.capture == null, "Escape stops listening")
	_type(KEY_ENTER)
	_screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.ok(_screen.model.capture == null, "losing focus stops listening")
	_type(KEY_DOWN)
	t.ok(not _screen.hub.sampler.focused, "unfocused")
	_screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	t.ok(_screen.hub.sampler.focused, "focused again")
	_type(KEY_BACKSPACE)
	t.equal(_closed, 1, "Backspace leaves")
	_closed = 0


# Hints name the buttons as the shown controller does.
func _hints(t: Check) -> void:
	_screen.model.pad_style = "nintendo"
	t.ok(_screen.model.hint().contains("A or Enter chooses. B or Backspace"), "Nintendo names")
	_screen.model.activate("test")
	t.ok(_screen.model.message.contains("Plus"), "Nintendo Start is Plus")
	_screen.model.testing = false
	_screen.model.pad_style = "playstation"
	t.ok(_screen.model.hint().contains("Cross or Enter"), "PlayStation names")
	_screen.model.pad_style = "xbox"


func _lit(action: String) -> bool:
	return _screen.view.panel.lamps[action].get_meta("lit")
