# Small nodes the match's effects are built from.
extends RefCounted


## A point fixed to a part of a body, for a trail to follow.
static func marker(parent: Node3D, at: Vector3) -> Node3D:
	var result := Node3D.new()
	result.position = at
	parent.add_child(result)
	return result


## What a trail hangs on, on the sword that is seen (model may be null): two
## markers along the blade, and two across the point for a thrust's streak.
## Children of the sword, so they follow it and its drawn length.
static func weapon_markers(model: Node3D, blade: Node3D) -> Array:
	if model != null:
		var sword: Node3D = model.weapon
		return [[marker(sword, Vector3(0.0, 0.0, -0.16)), marker(sword, Vector3(0.0, 0.0, -1.1))],
				[marker(sword, Vector3(0.0, -0.035, -1.08)), marker(sword, Vector3(0.0, 0.035, -1.08))]]
	return [[marker(blade, Vector3(-0.45, 0.0, 0.0)), marker(blade, Vector3(0.5, 0.0, 0.0))],
			[marker(blade, Vector3(0.49, -0.035, 0.0)), marker(blade, Vector3(0.49, 0.035, 0.0))]]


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
