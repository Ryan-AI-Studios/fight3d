# A short column of large choices, moved through with any controller or the
# keyboard. Whoever owns it reads the input and says what was chosen.
extends CenterContainer

const Styles := preload("res://ui/styles.gd")

signal clicked(id: String)

var cursor: int = 0
var _ids: Array[String] = []
var _buttons: Array[Button] = []
var _lines: Array[Label] = []
var _title: Label
var _note: Label
var _column: VBoxContainer
var _size: int = 44


## title_size 0 leaves the title out.
func build(item_size: int = 44, title_size: int = 110) -> void:
	_size = item_size
	theme = Styles.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_column = VBoxContainer.new()
	# Closer in a long menu, which takes the smaller rows, so that it fits.
	_column.add_theme_constant_override("separation", 8 if item_size < 34 else 10)
	add_child(_column)
	_title = _line(title_size if title_size > 0 else _size)
	_title.visible = title_size > 0
	_note = _line(28)


func _line(size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	_column.add_child(label)
	return label


## items holds [id, text] pairs, with a third part for a line under that choice.
## note is the line of help below them all.
func show_items(title: String, items: Array, note: String = "") -> void:
	for button: Button in _buttons:
		_column.remove_child(button)
		button.queue_free()
	for label: Label in _lines:
		_column.remove_child(label)
		label.queue_free()
	_buttons.clear()
	_lines.clear()
	_ids.clear()
	_title.text = title
	_note.text = note
	for item: Array in items:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = item[1]
		button.custom_minimum_size.x = 760
		button.add_theme_font_size_override("font_size", _size)
		button.pressed.connect(_on_pressed.bind(item[0]))
		_column.add_child(button)
		_buttons.append(button)
		_ids.append(item[0])
		if item.size() > 2:
			var under: Label = _line(28)
			under.text = item[2]
			under.add_theme_color_override("font_color", Styles.DIM)
			_lines.append(under)
	_column.move_child(_note, -1)
	cursor = clampi(cursor, 0, _ids.size() - 1)
	_paint()


# A click moves the cursor there too, so that what follows acts on it.
func _on_pressed(id: String) -> void:
	point_at(id)
	clicked.emit(id)


func set_text(id: String, text: String) -> void:
	_buttons[_ids.find(id)].text = text


func text_of(id: String) -> String:
	return _buttons[_ids.find(id)].text


func current() -> String:
	return _ids[cursor]


func point_at(id: String) -> void:
	cursor = maxi(_ids.find(id), 0)
	_paint()


func move(by: int) -> void:
	cursor = posmod(cursor + by, _ids.size())
	_paint()


func _paint() -> void:
	for i: int in _buttons.size():
		var style := Styles.box(Styles.CHOSEN if i == cursor else Styles.PLAIN, i == cursor)
		for state: String in ["normal", "hover", "pressed"]:
			_buttons[i].add_theme_stylebox_override(state, style)
