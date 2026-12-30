# The move list, over a match or the first screen: one fighter's moves in the
# viewer's own buttons. Left and right change the fighter, up and down scroll.
extends "res://ui/practice_menu.gd"

const Rows := preload("res://modes/move_rows.gd")
const Words := preload("res://ui/move_words.gd")
const Loader := preload("res://data/loader.gd")
const FighterPick := preload("res://ui/fighter_pick.gd")
const Styles := preload("res://ui/styles.gd")
const Codes := preload("res://input/codes.gd")
const Sampler := preload("res://input/sampler.gd")

const SIZE: int = 28
const TITLE_SIZE: int = 48
const WIDTH: int = 1580
const HEIGHT: int = 850
## The width of each column: input, name, height, effect.
const COLUMNS: Array[int] = [700, 460, 120, 220]
const INDENT: int = 36
## How far one press scrolls, and when and how often a held one repeats.
const STEP: int = 90
const WAIT: float = 0.35
const REPEAT: float = 0.07
const HELP: String = "Left and right: other fighter.   Up and down: scroll.   %s goes back."
const SHOULDERS: Dictionary = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}

## Asked for [layout, style] with the device last pressed, or -1 before any.
var source: Callable
var names: Array = FighterPick.NAMES.map(func(item: Array) -> String: return item[0])
var at: int = 0
## The fighters as a match has loaded them. Any other is read from its files.
var known: Array = []
var scroller: ScrollContainer
var table: VBoxContainer
var title: Label
var help: Label
var _device: int = -1
var _shown: String = ""
## "up" or "down" while held, and the time until it scrolls again.
var _held: String = ""
var _again: float = 0.0
## What holds it: the device, and "key", "button" or "axis".
var _holder: Array = []


## fighter is whose list comes first.
func open(fighter: String, from: Callable, device: int = -1) -> void:
	source = from
	_device = device
	at = maxi(names.find(fighter), 0)
	build()
	list.visible = false
	var center := CenterContainer.new()
	center.theme = Styles.theme()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var back: StyleBoxFlat = Styles.box(Styles.BACKGROUND)
	back.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", back)
	center.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	title = _label("", TITLE_SIZE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	scroller = ScrollContainer.new()
	scroller.custom_minimum_size = Vector2(WIDTH, HEIGHT)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroller)
	table = VBoxContainer.new()
	scroller.add_child(table)
	help = _label("", SIZE)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help)
	_fill()


static func _label(text: String, size: int, width: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size", size)
	return label


func _fill() -> void:
	var given: Array = source.call(_device)
	_shown = "%d %s" % [at, str(given)]
	for child: Node in table.get_children():
		table.remove_child(child)
		child.queue_free()
	var fighter: String = names[at]
	title.text = "<   Moves: %s   >" % FighterPick.NAMES[at][1]
	help.text = HELP % Words.back(given[0], given[1])
	var loaded: Dictionary = _fighter(fighter)
	if loaded.has("error"):
		# A number being edited: say which, as the loader does.
		var said: Label = _label(loaded.error, SIZE, WIDTH - INDENT)
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		table.add_child(said)
		return
	for group: Dictionary in Rows.groups(loaded):
		var header: Label = _label(group.title, SIZE + 6)
		header.add_theme_color_override("font_color", Styles.CURSOR)
		table.add_child(header)
		for row: Dictionary in group.rows:
			table.add_child(_line(row, given[0], given[1]))


# What the match runs on, so that a file broken since then does not matter.
func _fighter(fighter: String) -> Dictionary:
	for known_one: Dictionary in known:
		if String(known_one.name).to_lower() == fighter:
			return known_one
	var both: Array[String] = [fighter, fighter]
	var read: Dictionary = Loader.load_rules(both)
	return {"error": read.error} if read.error != "" else read.rules.fighters[0]


func _line(row: Dictionary, layout: Dictionary, style: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	var indent: int = INDENT * (int(row.indent) + 1)
	var space := Control.new()
	space.custom_minimum_size.x = indent
	line.add_child(space)
	var texts: Array = [Words.input(row, layout, style), row.name, row.height, row.hit]
	for i: int in texts.size():
		var label: Label = _label(texts[i], SIZE, COLUMNS[i] - (indent if i == 0 else 0))
		# A long pair of buttons goes on to a second line, never off the edge.
		if i == 0:
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_child(label)
	return line


func _process(delta: float) -> void:
	if "%d %s" % [at, str(source.call(_device))] != _shown:
		_fill()
	if _held == "":
		return
	_again -= delta
	while _again <= 0.0:
		_again += REPEAT
		_scroll(_held)


func _scroll(way: String) -> void:
	scroller.scroll_vertical += STEP if way == "down" else -STEP


func _turn(by: int) -> void:
	at = posmod(at + by, names.size())
	scroller.scroll_vertical = 0
	_fill()


func _unhandled_input(event: InputEvent) -> void:
	var command: String = _reader.read(event)
	var device: int = Sampler.device_of(event)
	if device >= Sampler.KEYBOARD:
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		# A release, or a stick at rest, is not someone taking over.
		if event.is_pressed() if not event is InputEventJoypadMotion else command != "":
			_device = device
	_let_go(event)
	var button := event as InputEventJoypadButton
	if button != null and button.pressed and SHOULDERS.has(int(button.button_index)):
		_turn(SHOULDERS[int(button.button_index)])
		return
	match command:
		"up", "down":
			_held = command
			_holder = [device, _kind(event)]
			_again = WAIT
			_scroll(command)
		"left":
			_turn(-1)
		"right":
			_turn(1)
		"back", "stop":
			dismissed.emit()


static func _kind(event: InputEvent) -> String:
	if event is InputEventKey:
		return "key"
	return "axis" if event is InputEventJoypadMotion else "button"


# The held direction ends with the release of whatever held it.
func _let_go(event: InputEvent) -> void:
	if _held == "" or [Sampler.device_of(event), _kind(event)] != _holder:
		return
	var key := event as InputEventKey
	var button := event as InputEventJoypadButton
	var motion := event as InputEventJoypadMotion
	if key != null and not key.pressed and _reader.KEYS.get(Codes.physical(key), "") == _held:
		_held = ""
	elif button != null and not button.pressed \
			and _reader.BUTTONS.get(int(button.button_index), "") == _held:
		_held = ""
	elif motion != null and motion.axis == JOY_AXIS_LEFT_Y \
			and absf(motion.axis_value) < _reader.LET_GO:
		_held = ""
