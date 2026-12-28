# The first screen: two players, against the computer or free practice. It runs
# one match at a time and comes back when the match is left.
extends Node

const ListMenu := preload("res://ui/list_menu.gd")
const MenuInput := preload("res://ui/menu_input.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const ComputerMatch := preload("res://modes/computer_match.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Styles := preload("res://ui/styles.gd")

const MODES: Array[String] = ["two", "computer", "practice"]
const HELP: String = "Up and down to choose.  A or Enter to select.  B or Backspace to go back."
const MAIN: Array = [["two", "Two Players"], ["computer", "Against the Computer"],
	["practice", "Free Practice"], ["quit", "Quit"]]
const PICK: Array = [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"], ["back", "Back"]]

var menu: ListMenu
## The match being played, or null on the first screen.
var running: MatchMode
var _reader := MenuInput.new()
var _layer: CanvasLayer
var _picking: bool = false


func _ready() -> void:
	Input.set_ignore_joypad_on_unfocused_application(true)
	_layer = CanvasLayer.new()
	add_child(_layer)
	var background := ColorRect.new()
	background.color = Styles.BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(background)
	menu = ListMenu.new()
	_layer.add_child(menu)
	menu.build()
	menu.clicked.connect(choose)
	_show_main("two")
	# The verifier requires this line, so a scene that fails to load is noticed.
	print("Main scene ready")
	_start_asked_for(OS.get_cmdline_user_args())


# A direct way into each mode, for tests and pictures:
# -- --mode=two|computer|practice [--level=easy|normal|hard]
func _start_asked_for(args: PackedStringArray) -> void:
	var mode: String = ""
	var level: String = "normal"
	for arg: String in args:
		if arg.begins_with("--mode=") and MODES.has(arg.get_slice("=", 1)):
			mode = arg.get_slice("=", 1)
		elif arg.begins_with("--level=") and Levels.NAMES.has(arg.get_slice("=", 1)):
			level = arg.get_slice("=", 1)
	if mode != "":
		start(mode, level)


## press is what chose the mode; in a one-player mode its device is player 1.
func start(mode: String, level: String = "normal", press: InputEvent = null) -> void:
	if running != null:
		return
	if mode == "computer":
		var against := ComputerMatch.new()
		against.level = level
		running = against
	elif mode == "practice":
		running = PracticeMatch.new()
	else:
		running = MatchMode.new()
	running.left.connect(back)
	_layer.visible = false
	add_child(running)
	running.join_first(press)


## Ends the match and shows the first screen.
func back() -> void:
	if running == null:
		return
	remove_child(running)
	running.queue_free()
	running = null
	_reader.held.clear()
	_layer.visible = true
	_show_main("computer" if _picking else menu.current())


func _show_main(at: String) -> void:
	_picking = false
	menu.show_items("Fight3D", MAIN, HELP)
	menu.point_at(at)


func choose(id: String, press: InputEvent = null) -> void:
	if running != null:
		return
	if _picking:
		if id == "back":
			_show_main("computer")
		else:
			start("computer", id, press)
	elif id == "computer":
		_picking = true
		menu.show_items("Against the Computer", PICK, HELP)
		menu.point_at("normal")
	elif id == "quit":
		get_tree().quit()
	else:
		start(id, "normal", press)


func _unhandled_input(event: InputEvent) -> void:
	if running != null:
		return
	var command: String = _reader.read(event)
	if command == "":
		return
	get_viewport().set_input_as_handled()
	match command:
		"up":
			menu.move(-1)
		"down":
			menu.move(1)
		"accept":
			choose(menu.current(), event)
		"back", "stop":
			if _picking:
				_show_main("computer")
