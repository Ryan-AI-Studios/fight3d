# What a Lesson writes over the fight: which step, what to do, how often it has
# been done and what is being said about it. Large, to be read from a sofa.
extends CanvasLayer

const WIDTH: float = 1500.0

var heading: Label
var task: Label
var count: Label
var say: Label


func build() -> void:
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -WIDTH * 0.5
	box.offset_right = WIDTH * 0.5
	box.offset_top = 150.0
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.02, 0.02, 0.04, 0.72)
	back.set_corner_radius_all(14)
	back.set_content_margin_all(18)
	box.add_theme_stylebox_override("panel", back)
	add_child(box)
	var column := VBoxContainer.new()
	box.add_child(column)
	heading = _line(column, 30, Color(0.7, 0.75, 0.85))
	task = _line(column, 46, Color.WHITE)
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	count = _line(column, 34, Color(0.7, 0.75, 0.85))
	say = _line(column, 40, Color(0.55, 0.85, 1.0))
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _line(parent: Control, size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	parent.add_child(label)
	return label
