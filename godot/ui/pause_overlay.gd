# What covers the fight while it waits for a lost controller, and for half a
# second after, so that nobody is hit the moment their player is back. It only
# counts ticks outside the simulation, which does not know about the wait.
extends CanvasLayer

const Codes := preload("res://input/codes.gd")
const Hub := preload("res://input/hub.gd")
const Labels := preload("res://input/labels.gd")
const Router := preload("res://input/router.gd")
const Styles := preload("res://ui/styles.gd")

const READY_TICKS: int = 30
const SHOWN_KEYS: int = 4

var title: Label
var detail: Label
var _shade: ColorRect
var _hub: Hub
var _router: Router
var _ticks_left: int = 0


func watch(hub: Hub) -> void:
	_hub = hub
	_router = hub.router
	_router.returned.connect(_on_returned)
	visible = false
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 30)
	add_child(column)
	title = _line(column, 140)
	detail = _line(column, 36)


func _line(parent: Control, size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	parent.add_child(label)
	return label


func waiting() -> bool:
	return _router.lost.has(true) or _ticks_left > 0


# Call once in each tick the match waits, unless the controls are open.
func tick() -> void:
	if not _router.lost.has(true):
		_ticks_left = maxi(_ticks_left - 1, 0)


# covered: another screen is on top.
func refresh(covered: bool) -> void:
	visible = waiting() and not covered
	if not visible:
		return
	var lost: bool = _router.lost.has(true)
	_shade.color = Color(0.0, 0.0, 0.0, 0.7 if lost else 0.3)
	title.text = "Paused" if lost else "Ready"
	detail.text = _help() if lost else ""


# The first few keys that would bring a lost player onto a shared keyboard.
func share_keys() -> Array[Key]:
	return _router.share_keys(_hub.profiles).slice(0, SHOWN_KEYS)


func _help() -> String:
	var both: bool = not _router.lost.has(false)
	var slot: int = _router.lost.find(true)
	var who: String = "Players 1 and 2: your controllers are disconnected." if both \
			else "Player %d's controller is disconnected." % (slot + 1)
	var keys: String = "Or press Enter to play on with the keyboard."
	if _router.devices.has(Router.KEYBOARD):
		var names: PackedStringArray = []
		for code: Key in share_keys():
			names.append(Labels.text(Codes.key(code), "xbox"))
		keys = "Or share the keyboard: press one of %s." % ", ".join(names)
	return "%s\n\nTurn the controller back on and press any button on it.\n%s\n\nEsc or Start: controls" \
			% [who, keys]


func _on_returned(_slot: int) -> void:
	_ticks_left = READY_TICKS
