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
const Volume := preload("res://view/sound/volume.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")
const FighterPick := preload("res://ui/fighter_pick.gd")

const MODES: Array[String] = ["two", "computer", "practice"]
const HELP: String = "Up and down to choose.  A or Enter to select.  B or Backspace to go back."
const SOUND_HELP: String = "Left and right to change the volume.  B or Backspace to go back."
const VOLUMES: Dictionary = {"master": "All sound", "effects": "Effects"}
const MAIN: Array = [["two", "Two Players"], ["computer", "Against the Computer"],
	["practice", "Free Practice"], ["sound", "Sound"], ["quit", "Quit"]]
const PICK: Array = [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"], ["back", "Back"]]

var menu: ListMenu
## The match being played, or null on the first screen.
var running: MatchMode
var _reader := MenuInput.new()
var _layer: CanvasLayer
var _picking: bool = false
var _sounding: bool = false
var fighters := FighterPick.new()
## Where the volume is saved. Tests change it before adding the screen.
var save_folder: String = "user://"
var volume: Dictionary
## Plays a blow when the volume changes, so that the change is heard.
var sample: SoundPlayer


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
	volume = Volume.read(save_folder)
	Volume.apply(volume)
	sample = SoundPlayer.new()
	add_child(sample)
	_show_main("two")
	# The verifier requires this line, so a scene that fails to load is noticed.
	print("Main scene ready")
	_start_asked_for(OS.get_cmdline_user_args())


# A direct way into each mode, for tests and pictures:
# -- --mode=two|computer|practice [--level=easy|normal|hard] [--fighters=itsuki,shihou]
func _start_asked_for(args: PackedStringArray) -> void:
	var mode: String = ""
	var level: String = "normal"
	for arg: String in args:
		if arg.begins_with("--mode=") and MODES.has(arg.get_slice("=", 1)):
			mode = arg.get_slice("=", 1)
		elif arg.begins_with("--level=") and Levels.NAMES.has(arg.get_slice("=", 1)):
			level = arg.get_slice("=", 1)
		elif arg.begins_with("--fighters="):
			var named: PackedStringArray = arg.get_slice("=", 1).split(",")
			var known: Array = FighterPick.NAMES.map(func(item: Array) -> String: return item[0])
			if named.size() == 2 and known.has(named[0]) and known.has(named[1]):
				fighters.chosen.assign(named)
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
	running.fighters.assign(fighters.chosen)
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
	var left: String = fighters.mode
	fighters.mode = ""
	_show_main(left if left != "" else ("computer" if _picking else menu.current()))


func _show_main(at: String) -> void:
	_picking = false
	_sounding = false
	menu.show_items("Fight3D", MAIN, HELP)
	menu.point_at(at)


func choose(id: String, press: InputEvent = null) -> void:
	if running != null:
		return
	if fighters.picking():
		if id == "back":
			_fighter_back()
		elif fighters.choose(id):
			start(fighters.mode, fighters.level, press)
		else:
			_show_fighters()
	elif _sounding:
		if id == "back":
			_show_main("sound")
		else:
			_turn(id, 1)
	elif id == "sound":
		_sounding = true
		var items: Array = []
		for name: String in VOLUMES:
			items.append([name, _volume_text(name)])
		items.append(["back", "Back"])
		menu.show_items("Sound", items, SOUND_HELP)
		menu.point_at("master")
	elif _picking:
		if id == "back":
			_show_main("computer")
		else:
			_pick_fighters("computer", id)
	elif id == "computer":
		_picking = true
		menu.show_items("Against the Computer", PICK, HELP)
		menu.point_at("normal")
	elif id == "quit":
		get_tree().quit()
	else:
		_pick_fighters(id, "normal")


func _pick_fighters(mode: String, level: String) -> void:
	_picking = false
	fighters.begin(mode, level)
	_show_fighters()


func _show_fighters() -> void:
	menu.show_items(fighters.title(), fighters.items(), HELP)
	menu.point_at(fighters.chosen[fighters.side])


func _fighter_back() -> void:
	var mode: String = fighters.mode
	if fighters.back():
		_show_fighters()
	elif mode == "computer":
		_picking = true
		menu.show_items("Against the Computer", PICK, HELP)
		menu.point_at(fighters.level)
	else:
		_show_main(mode)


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
		"left", "right":
			if _sounding and VOLUMES.has(menu.current()):
				_turn(menu.current(), 1 if command == "right" else -1, false)
		"accept":
			choose(menu.current(), event)
		"back", "stop":
			if fighters.picking():
				_fighter_back()
			elif _picking:
				_show_main("computer")
			elif _sounding:
				_show_main("sound")


func _volume_text(name: String) -> String:
	return "%s: %d%%" % [VOLUMES[name], int(volume[name]) * 100 / Volume.STEPS]


# One step louder or quieter. Choosing it goes round from full back to silent.
func _turn(name: String, by: int, around: bool = true) -> void:
	var value: int = int(volume[name]) + by
	volume[name] = posmod(value, Volume.STEPS + 1) if around else clampi(value, 0, Volume.STEPS)
	Volume.apply(volume)
	Volume.save(save_folder, volume)
	menu.set_text(name, _volume_text(name))
	sample.play("hit_light", 1, get_viewport().get_visible_rect().size * 0.5)
