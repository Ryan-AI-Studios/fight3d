# The first screen: two players, against the computer or free practice. It runs
# one match at a time and comes back when the match is left.
extends Node

const ListMenu := preload("res://ui/list_menu.gd")
const MenuInput := preload("res://ui/menu_input.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const ComputerMatch := preload("res://modes/computer_match.gd")
const PracticeMatch := preload("res://modes/practice_match.gd")
const LessonMatch := preload("res://modes/lesson_match.gd")
const Steps := preload("res://modes/lessons/itsuki.gd")
const Progress := preload("res://modes/lessons/progress.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Styles := preload("res://ui/styles.gd")
const Volume := preload("res://view/sound/volume.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")
const FighterPick := preload("res://ui/fighter_pick.gd")
const MoveList := preload("res://ui/move_list.gd")
const Store := preload("res://input/store.gd")
const Labels := preload("res://input/labels.gd")
const Sampler := preload("res://input/sampler.gd")

const MODES: Array[String] = ["two", "computer", "practice", "lesson"]
const HELP: String = "Up and down to choose.  A or Enter to select.  B or Backspace to go back."
const SOUND_HELP: String = "Left and right to change the setting.  B or Backspace to go back."
const MAIN: Array = [["two", "Two Players"], ["computer", "Against the Computer"],
	["practice", "Free Practice"], ["lessons", "Lessons"], ["moves", "Moves"],
	["sound", "Sound"], ["quit", "Quit"]]
const PICK: Array = [["easy", "Easy"], ["normal", "Normal"], ["hard", "Hard"], ["back", "Back"]]

var menu: ListMenu
## The match being played, or null on the first screen.
var running: MatchMode
var _reader := MenuInput.new()
var _layer: CanvasLayer
var fighters := FighterPick.new()
## Which screen the menu shows: "main", "computer", "sound" or "lessons". The
## lists of fighters are shown over "main" or "computer".
var _screen: String = "main"
## Where the volume is saved. Tests change it before adding the screen.
var save_folder: String = "user://"
var volume: Dictionary
## Plays a blow when the volume changes, so that the change is heard.
var sample: SoundPlayer
## The move list, while it is open.
var moves: MoveList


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
# -- --mode=two|computer|practice|lesson [--level=easy|normal|hard]
# [--fighters=itsuki,shihou] [--lesson=id]
func _start_asked_for(args: PackedStringArray) -> void:
	var mode: String = ""
	var level: String = "normal"
	var lesson: String = ""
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
		elif arg.begins_with("--lesson="):
			lesson = arg.get_slice("=", 1)
	if mode != "":
		start(mode, lesson if mode == "lesson" else level)


## press is what chose the mode; in a one-player mode its device is player 1.
## level is the computer's, or the Lesson's name.
func start(mode: String, level: String = "normal", press: InputEvent = null) -> void:
	if running != null:
		return
	if mode == "computer":
		var against := ComputerMatch.new()
		against.level = level
		running = against
	elif mode == "practice":
		running = PracticeMatch.new()
	elif mode == "lesson":
		var taught := LessonMatch.new()
		if Steps.LESSONS.any(func(each: Dictionary) -> bool: return each.id == level):
			taught.lesson_id = level
		running = taught
	else:
		running = MatchMode.new()
	# Only Itsuki has Lessons so far, whoever was picked last.
	if mode != "lesson":
		running.fighters.assign(fighters.chosen)
	running.left.connect(back)
	_layer.visible = false
	add_child(running)
	running.join_first(press)


## Ends the match and shows the first screen.
func back() -> void:
	if running == null:
		return
	var played: String = (running as LessonMatch).lesson_id if running is LessonMatch else ""
	remove_child(running)
	running.queue_free()
	running = null
	_reader.held.clear()
	_layer.visible = true
	var left: String = fighters.mode
	fighters.mode = ""
	# A Lesson is left for the list of Lessons, on the one just played.
	if played != "":
		var chosen: String = played if played != "" else menu.current()
		_show_lessons()
		menu.point_at(chosen)
	elif left != "":
		_show_main(left)
	else:
		_show_main(menu.current() if _screen == "main" else _screen)


func _show_main(at: String) -> void:
	_screen = "main"
	# A volume may have been changed in a match.
	volume = Volume.read(save_folder)
	menu.show_items("Fight3D", MAIN, HELP)
	menu.point_at(at)


func _show_lessons() -> void:
	_screen = "lessons"
	var done: Dictionary = Progress.read(save_folder)
	var items: Array = []
	for lesson: Dictionary in Steps.LESSONS:
		items.append([lesson.id, "%s   %d of %d done" % [lesson.title,
				Progress.count(lesson, done), lesson.steps.size()]])
	items.append(["back", "Back"])
	menu.show_items("Lessons: %s" % Steps.FIGHTER, items,
			"Shihou has no Lessons yet: they are played with Itsuki.\n" + HELP)
	menu.point_at(items[0][0])


# With no one joined, the buttons are player 1's, for whatever was last pressed.
func _show_moves(press: InputEvent) -> void:
	var profile: Object = Store.load_profile(save_folder, 0).profile
	moves = MoveList.new()
	add_child(moves)
	moves.open(fighters.chosen[0], func(device: int) -> Array:
		return [profile.layouts["pad" if device >= 0 else "kb_solo"],
				Labels.style_for(Input.get_joy_name(device) if device >= 0 else "")],
			maxi(Sampler.device_of(press), -1) if press != null else -1)
	moves.dismissed.connect(_close_moves)


func _close_moves() -> void:
	remove_child(moves)
	moves.queue_free()
	moves = null
	_reader.held.clear()
	menu.point_at("moves")


func _show_sound() -> void:
	_screen = "sound"
	var items: Array = []
	for name: String in Volume.NAMES:
		items.append([name, Volume.text(name, volume)])
	items.append(["back", "Back"])
	menu.show_items("Sound", items, SOUND_HELP)
	menu.point_at("master")


func _back() -> void:
	if _screen != "main":
		_show_main(_screen)


func choose(id: String, press: InputEvent = null) -> void:
	if running != null or moves != null:
		return
	if fighters.picking():
		if id == "back":
			_fighter_back()
		elif fighters.choose(id):
			start(fighters.mode, fighters.level, press)
		else:
			_show_fighters()
		return
	if id == "back":
		_back()
		return
	match _screen:
		"sound":
			if Volume.NAMES.has(id):
				_turn(id, 1)
		"computer":
			_pick_fighters("computer", id)
		"lessons":
			start("lesson", id, press)
		"main":
			match id:
				"computer":
					_show_levels("normal")
				"lessons":
					_show_lessons()
				"moves":
					_show_moves(press)
				"sound":
					_show_sound()
				"quit":
					get_tree().quit()
				_:
					_pick_fighters(id, "normal")


func _show_levels(at: String) -> void:
	_screen = "computer"
	menu.show_items("Against the Computer", PICK, HELP)
	menu.point_at(at)


func _pick_fighters(mode: String, level: String) -> void:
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
		_show_levels(fighters.level)
	else:
		_show_main(mode)


func _unhandled_input(event: InputEvent) -> void:
	if running != null or moves != null:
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
			if _screen == "sound" and Volume.NAMES.has(menu.current()):
				_turn(menu.current(), 1 if command == "right" else -1, false)
		"accept":
			choose(menu.current(), event)
		"back", "stop":
			if fighters.picking():
				_fighter_back()
			else:
				_back()


# One step louder or quieter. Choosing it goes round from full back to silent.
func _turn(name: String, by: int, around: bool = true) -> void:
	if not Volume.turn(volume, name, by, around):
		return # already at that end: nothing to save or to hear
	Volume.apply(volume)
	Volume.save(save_folder, volume)
	menu.set_text(name, Volume.text(name, volume))
	sample.play("hit_light", 1, get_viewport().get_visible_rect().size * 0.5)
