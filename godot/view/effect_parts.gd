# Small nodes the match's effects are built from.
extends RefCounted


## A point fixed to a part of a body, for a trail to follow.
static func marker(parent: Node3D, at: Vector3) -> Node3D:
	var result := Node3D.new()
	result.position = at
	parent.add_child(result)
	return result


## The line about a changed setting, on its own layer under owner.
static func message_label(owner: Node) -> Label:
	var layer := CanvasLayer.new()
	owner.add_child(layer)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	# Above the fight's notice, which may run to two lines below it.
	label.offset_top = 835.0
	label.offset_bottom = 880.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	return label
