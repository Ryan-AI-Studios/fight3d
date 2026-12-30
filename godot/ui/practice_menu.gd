# The menu of Free Practice. It shows the settings it is given and says what was
# chosen; the practice match does it.
extends CanvasLayer

const ListMenu := preload("res://ui/list_menu.gd")
const MenuInput := preload("res://ui/menu_input.gd")

## by is -1 or 1 for left and right, and 0 for accept.
signal chosen(id: String, by: int)
signal dismissed

const NOTE: String = "Left and right change a setting.  B, Start or Escape closes."

var list: ListMenu
var _reader := MenuInput.new()


func build(size: int = 34) -> void:
	layer = 2
	var shade := ColorRect.new()
	# A long menu reaches the lines of help behind it, so those are dimmed further.
	shade.color = Color(0, 0, 0, 0.6 if size >= 34 else 0.88)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	list = ListMenu.new()
	add_child(list)
	list.build(size, 0)
	list.clicked.connect(func(id: String) -> void: chosen.emit(id, 0))


## items holds [id, text] pairs.
func show_items(items: Array, note: String = NOTE) -> void:
	list.show_items("", items, note)


func _unhandled_input(event: InputEvent) -> void:
	var command: String = _reader.read(event)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		# Nothing behind the menu hears the press.
		get_viewport().set_input_as_handled()
	match command:
		"up":
			list.move(-1)
		"down":
			list.move(1)
		"left":
			chosen.emit(list.current(), -1)
		"right":
			chosen.emit(list.current(), 1)
		"accept":
			chosen.emit(list.current(), 0)
		"back", "stop":
			dismissed.emit()
