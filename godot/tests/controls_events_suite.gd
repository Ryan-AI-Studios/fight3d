# What happens to the controls screen when devices, focus or the tree change
# under it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Events := preload("res://tests/input_events.gd")
const Hub := preload("res://input/hub.gd")
const HubNode := preload("res://input/hub_node.gd")
const Profile := preload("res://input/profile.gd")
const Router := preload("res://input/router.gd")
const Screen := preload("res://ui/controls_screen.gd")

var _folder: String


func run(t: Check) -> void:
	_folder = Events.clean_folder("screen_events")
	_dialog_click(t)
	_joins(t)
	_lost(t)
	_focus(t)
	_two_sticks(t)
	_tree(t)
	_guards(t)
	_nintendo(t)


func _screen() -> Screen:
	Events.clean_folder("screen_events")
	var screen := Screen.new()
	screen.setup(Hub.new(_folder))
	return screen


func _press(screen: Screen, index: int, device: int = 0) -> void:
	screen.handle(Events.button(index, true, device))
	screen.handle(Events.button(index, false, device))


func _type(screen: Screen, code: int) -> void:
	screen.handle(Events.key(code, true))
	screen.handle(Events.key(code, false))


func _dialog_click(t: Check) -> void:
	var screen := _screen()
	screen.model.activate("change:horizontal")
	_press(screen, JOY_BUTTON_Y)
	var cancel: Button = screen.view.buttons["cancel"]
	cancel.pressed.emit()
	t.ok(screen.model.dialog.is_empty(), "clicking Cancel closes the warning")
	t.ok(is_instance_valid(cancel) and cancel.is_queued_for_deletion(),
			"the clicked button is freed later, not inside its own signal")
	screen.free()


func _joins(t: Check) -> void:
	# The other player joining leaves the shown list alone.
	var screen := _screen()
	screen.model.activate("layout:kb_solo")
	screen.hub.router.devices[0] = 0
	screen.hub.joining = true
	_press(screen, JOY_BUTTON_A, 1)
	t.equal(screen.model.layout, "kb_solo", "another player's join keeps the list")
	screen.free()
	# Nor does the shown player's own join while a key is awaited.
	screen = _screen()
	screen.model.activate("layout:kb_solo")
	screen.model.activate("change:kick")
	screen.hub.joining = true
	_press(screen, JOY_BUTTON_A, 0)
	t.equal(screen.model.layout, "kb_solo", "a join keeps the list while listening")
	screen.hub.joining = false
	screen.model.layout = "pad" # however it came to change
	_type(screen, KEY_M)
	var key: String = "key:%d" % KEY_M
	t.equal(screen.hub.profiles[0].layouts["kb_solo"]["kick"], [[key]], "the key goes to its own list")
	t.ok(not str(screen.hub.profiles[0].layouts["pad"]).contains(key), "and not to the controller's")
	screen.free()
	# The same with a warning open.
	screen = _screen()
	screen.model.activate("change:horizontal")
	_press(screen, JOY_BUTTON_Y)
	screen.hub.joining = true
	screen.handle(Events.key(KEY_U, true))
	t.equal(screen.model.layout, "pad", "a join keeps the list behind a warning")
	screen.model.layout = "kb_solo"
	screen.model.activate("both")
	t.equal(screen.hub.profiles[0].layouts["pad"]["horizontal"], [["btn:3"]], "the button stays a button")
	screen.free()


func _lost(t: Check) -> void:
	var screen := _screen()
	screen.hub.router.devices.assign([0, 1])
	screen.model.activate("change:kick")
	screen.handle(Events.button(JOY_BUTTON_LEFT_STICK, true, 0))
	screen.model.connection_changed(1, false)
	t.ok(screen.model.capture != null, "another controller leaving keeps listening")
	screen.model.connection_changed(0, false)
	t.ok(screen.model.capture == null, "the controller in use leaving stops it")
	screen.model.activate("layout:kb_solo")
	screen.model.activate("change:kick")
	screen.hub.router.devices.assign([4, 5])
	screen.model.connection_changed(5, false)
	t.ok(screen.model.capture != null, "a controller leaving does not stop a key capture")
	screen.free()


func _focus(t: Check) -> void:
	var screen := _screen()
	screen.handle(Events.axis(JOY_AXIS_LEFT_X, 0.9))
	screen.model.set_focus(false)
	screen.model.set_focus(true)
	screen.model.activate("change:kick")
	screen.handle(Events.axis(JOY_AXIS_LEFT_X, 0.9))
	screen.handle(Events.axis(JOY_AXIS_LEFT_X, 0.0))
	t.ok(screen.model.capture == null, "a stick held before focus was lost is forgotten")
	screen.free()


func _two_sticks(t: Check) -> void:
	var screen := _screen()
	var row: int = screen.model.row
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.9, 0))
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.0, 1))
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.95, 0))
	t.equal(screen.model.row, row + 1, "an idle second stick causes no repeat")
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.9, 1))
	t.equal(screen.model.row, row + 2, "the second stick moves while the first is held")
	# Only the held controller's stick is ignored by a capture.
	screen.model.activate("change:kick")
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.0, 1))
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.95, 0))
	t.ok(screen.model.capture != null and screen.model.capture.inputs.is_empty(), "held stick ignored")
	screen.handle(Events.axis(JOY_AXIS_LEFT_Y, 0.9, 1))
	t.equal(screen.model.capture.inputs, ["ls:down"] as Array[String], "the other one is read")
	screen.free()


func _tree(t: Check) -> void:
	var node := HubNode.new()
	node.hub = Hub.new(_folder)
	var screen := _screen()
	for case: Array in [[node, node.hub.connection_changed], [screen, screen._on_connection]]:
		var owner: Node = case[0]
		var handler: Callable = case[1]
		for round_number: int in 2:
			owner.call("_enter_tree")
			t.ok(Input.joy_connection_changed.is_connected(handler), "listens on entering %d" % round_number)
			owner.call("_exit_tree")
			t.ok(not Input.joy_connection_changed.is_connected(handler), "stops on leaving %d" % round_number)
	node.free()
	screen.free()


func _guards(t: Check) -> void:
	var router := Router.new()
	var lost: Array[int] = []
	router.device_lost.connect(func(slot: int) -> void: lost.append(slot))
	router.disconnect_device(Router.NONE)
	t.ok(lost.is_empty() and not router.lost.has(true), "an empty slot cannot be lost")
	var profile := Profile.new()
	profile.assign("pad", "kick", ["btn:7", "btn:8"], true, false)
	profile.assign("pad", "kick", ["btn:7", "btn:7"], false, false)
	t.equal(profile.layouts["pad"]["kick"], [["btn:7", "btn:8"]], "one input twice is not a pair")
	profile.assign("pad", "kick", ["btn:7", "btn:7"], true, false)
	t.equal(profile.layouts["pad"]["kick"], [["btn:7", "btn:8"]], "and replaces nothing")


func _nintendo(t: Check) -> void:
	var screen := _screen()
	screen.model.menu.style_of = func(_device: int) -> String: return "nintendo"
	screen.model.pad_style = "nintendo"
	t.ok(screen.model.hint().contains("A or Enter chooses. B or Backspace"), "Nintendo hint")
	screen.model.row = 0
	screen.model.col = 1
	_press(screen, JOY_BUTTON_B)
	t.equal(screen.model.player, 1, "the right-hand button chooses")
	var closed: Array[int] = [0]
	screen.closed.connect(func() -> void: closed[0] += 1)
	_press(screen, JOY_BUTTON_A)
	t.equal(closed[0], 1, "the bottom button goes back")
	screen.free()
