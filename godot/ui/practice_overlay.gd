# What Free Practice writes over the fight: the last inputs, the last combo, who
# recovers first and what the recording is doing.
extends CanvasLayer

var inputs: Label
var combo: Label
var recovery: Label
var status: Label


func build() -> void:
	inputs = _label(Control.PRESET_TOP_LEFT, Vector2(60, 230), Vector2(600, 600), 26)
	combo = _label(Control.PRESET_TOP_RIGHT, Vector2(-660, 230), Vector2(600, 120), 34)
	combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	recovery = _label(Control.PRESET_TOP_WIDE, Vector2(0, 960), Vector2(0, 44), 30)
	status = _label(Control.PRESET_TOP_WIDE, Vector2(0, 170), Vector2(0, 100), 38)
	recovery.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _label(preset: Control.LayoutPreset, at: Vector2, size: Vector2, font: int) -> Label:
	var label := Label.new()
	label.set_anchors_preset(preset)
	label.offset_left = at.x
	label.offset_top = at.y
	label.offset_right = at.x + size.x
	label.offset_bottom = at.y + size.y
	label.add_theme_font_size_override("font_size", font)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	add_child(label)
	return label
