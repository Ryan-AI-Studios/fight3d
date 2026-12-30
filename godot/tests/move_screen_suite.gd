# The move list among other people's devices, and with a data file half edited.
extends RefCounted

const MoveList := preload("res://ui/move_list.gd")
const Presets := preload("res://input/presets.gd")
const Router := preload("res://input/router.gd")
const Loader := preload("res://data/loader.gd")
const Front := preload("res://modes/front.gd")
const Events := preload("res://tests/input_events.gd")
const Check := preload("res://tests/check.gd")


func run(t: Check) -> void:
	await _held(t)
	_whose_labels(t)
	_broken_file(t)
	await _shared_keyboard(t)


static func _screen(source: Callable) -> MoveList:
	var screen := MoveList.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.open("itsuki", source)
	return screen


static func _close(screen: MoveList) -> void:
	screen.get_parent().remove_child(screen)
	screen.queue_free()


# Whether the list still scrolls on by itself.
static func _goes_on(screen: MoveList) -> bool:
	screen.scroller.scroll_vertical = 0
	screen._process(MoveList.WAIT + MoveList.REPEAT)
	return screen.scroller.scroll_vertical > 0


func _held(t: Check) -> void:
	var given: Array = [Presets.build("standard", 0).pad, "xbox"]
	var screen := _screen(func(_device: int) -> Array: return given)
	# Scrolling needs the rows laid out.
	await (Engine.get_main_loop() as SceneTree).process_frame
	screen._unhandled_input(Events.key(KEY_DOWN, true))
	for other: InputEvent in [Events.axis(JOY_AXIS_LEFT_Y, 0.0, 0),
			Events.button(JOY_BUTTON_DPAD_DOWN, false, 0)]:
		screen._unhandled_input(other)
		t.ok(_goes_on(screen), "a held key is not let go by a controller")
	screen._unhandled_input(Events.key(KEY_DOWN, false))
	t.ok(not _goes_on(screen), "but by its own release")
	screen._unhandled_input(Events.axis(JOY_AXIS_LEFT_Y, 1.0, 0))
	screen._unhandled_input(Events.axis(JOY_AXIS_LEFT_Y, 0.0, 1))
	t.ok(_goes_on(screen), "a held stick is not let go by another's at rest")
	screen._unhandled_input(Events.axis(JOY_AXIS_LEFT_Y, 0.0, 0))
	t.ok(not _goes_on(screen), "but by its own")
	_close(screen)


func _whose_labels(t: Check) -> void:
	var asked: Array = [-1]
	var pad: Dictionary = Presets.build("standard", 0).pad
	var screen := _screen(func(device: int) -> Array:
		asked[0] = device
		return [pad, "xbox"])
	screen._unhandled_input(Events.button(JOY_BUTTON_DPAD_DOWN, true, 2))
	screen._process(0.0)
	t.equal(asked[0], 2, "a press says whose labels")
	for quiet: InputEvent in [Events.button(JOY_BUTTON_A, false, 3), Events.key(KEY_L, false),
			Events.axis(JOY_AXIS_LEFT_Y, 0.1, 4)]:
		screen._unhandled_input(quiet)
		screen._process(0.0)
		t.equal(asked[0], 2, "a release or a resting stick does not")
	screen._unhandled_input(Events.axis(JOY_AXIS_LEFT_Y, 1.0, 4))
	screen._process(0.0)
	t.equal(asked[0], 4, "a pushed stick does")
	_close(screen)


func _broken_file(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["itsuki", "shihou"] as Array[String]).rules
	var pad: Dictionary = Presets.build("standard", 0).pad
	var home: String = Loader.home
	Loader.home = "user://no_such_data"
	var screen := _screen(func(_device: int) -> Array: return [pad, "xbox"])
	t.equal(screen.title.text, "<   Moves: Itsuki   >", "a file that cannot be read: the title stays")
	t.ok(screen.table.get_child_count() == 1
			and (screen.table.get_child(0) as Label).text.contains("file not found"),
			"and the loader's error stands for the rows")
	_close(screen)
	screen = MoveList.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	screen.known = rules.fighters
	screen.open("shihou", func(_device: int) -> Array: return [pad, "xbox"])
	t.ok(screen.table.get_child_count() > 20, "a match's own rules do not need the files")
	_close(screen)
	Loader.home = home


func _shared_keyboard(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var front := Front.new()
	front.save_folder = Events.clean_folder("move_screen")
	tree.root.add_child(front)
	front.fighters.chosen.assign(["itsuki", "shihou"])
	front.start("two")
	var game: Node = front.running
	game.hub_node.hub.router.devices[0] = Router.KEYBOARD
	game.hub_node.hub.router.devices[1] = Router.KEYBOARD
	var keys: Array = []
	for slot: int in 2:
		var bound: String = game.hub_node.hub.profiles[slot].layouts.kb_shared.guard[0][0]
		keys.append(bound.get_slice(":", 1).to_int())
	for case: Array in [[keys[1], "Shihou", "player 2's key"], [KEY_F9, "Shihou", "a key of neither"],
			[keys[0], "Itsuki", "player 1's key"]]:
		game._unhandled_input(Events.key(case[0], true))
		game._unhandled_input(Events.key(case[0], false))
		game.open_controls()
		game._on_chosen("moves", 0)
		t.equal((game.menu as MoveList).title.text, "<   Moves: %s   >" % case[1], case[2])
		game.close_menu()
	front.back()
	await tree.process_frame
	tree.root.remove_child(front)
	front.queue_free()
	await tree.process_frame
