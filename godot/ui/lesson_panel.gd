# What a Lesson writes under the fighters: which step, what to do, how often it
# has been done and what is being said about it. Large, to be read from a sofa.
extends CanvasLayer

const WIDTH: float = 1600.0
## Above the help line, growing upward so that nobody's head or sword is covered.
const BOTTOM: float = -74.0
## Share of the picture's height, from the bottom, to keep the floor under the
## fighters above: the box with two lines of task and one of hint, which takes
## 0.30, and room for a foot that is nearer the camera than its fighter.
const COVERS: float = 0.33

var heading: Label
var task: Label
var count: Label
var say: Label


func build() -> void:
	# Over the menu's shade, so that "finished" is not greyed out.
	layer = 3
	var box := PanelContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -WIDTH * 0.5
	box.offset_right = WIDTH * 0.5
	box.offset_top = BOTTOM
	box.offset_bottom = BOTTOM
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.02, 0.02, 0.04, 0.72)
	back.set_corner_radius_all(14)
	back.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", back)
	add_child(box)
	var column := VBoxContainer.new()
	box.add_child(column)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 60)
	column.add_child(top)
	heading = _line(top, 30, Color(0.7, 0.75, 0.85))
	count = _line(top, 30, Color(0.7, 0.75, 0.85))
	task = _line(column, 44, Color.WHITE)
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
