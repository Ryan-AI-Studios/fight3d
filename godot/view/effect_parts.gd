# Small nodes the match's effects are built from.
extends RefCounted

const Effects := preload("res://view/effects/effects.gd")
const Reactions := preload("res://sim/reactions.gd")
const Units := preload("res://view/units.gd")
const StageParts := preload("res://view/stage/parts.gd")
const Bodies := preload("res://view/bodies.gd")
const SpringKeys := preload("res://view/model/spring_keys.gd")

## Ticks before a fall ends at which the body reaches the floor.
const FLOOR_EARLY: int = 5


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
	# A staff is where its stand-in has it, so the unseen one's marks will do.
	if model != null and model.weapon != null:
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


## The tick of the spring a fighter is in, or 0, if it has moved since seen: a
## freeze holds it, and nothing may come twice for that.
static func spring_tick(seen: Array, i: int, fighter: Dictionary) -> int:
	var now: int = fighter.action_tick if fighter.action == Reactions.SPRING else 0
	var moved: bool = now != int(seen[i])
	seen[i] = now
	return now if moved else 0


## Plays the dust of a fall, and a throw's slam, once the body is down. falling
## and slam hold each fighter's waiting event, or null.
static func land(effects: Effects, falling: Array, slam_wait: Array, sprung: Array, i: int,
		fighter: Dictionary, rules: Dictionary) -> void:
	# A small ring of dust where a spring's feet come down.
	var tick_up: int = spring_tick(sprung, i, fighter)
	if tick_up > 0 and tick_up == SpringKeys.lands(Bodies.staffed(rules.fighters[fighter.who].name)):
		effects.play({"kind": "land", "position": Units.point(fighter.x, 0, fighter.z),
				"strength": 0.0, "who": i})
	if falling[i] == null and slam_wait[i] == null:
		return
	# A slam has one dust: with the stage's on, the two blows here raise none.
	effects.hits.floor_dust = slam_wait[i] == null or not StageParts.dust
	var tick: int = fighter.action_tick if fighter.action == Reactions.FALL else int(rules.combat.fall_ticks)
	if tick >= int(rules.combat.fall_ticks) - FLOOR_EARLY:
		if falling[i] != null:
			# Where the body comes down, not where the blow met it.
			var dust: Dictionary = falling[i]
			dust.position = Units.point(fighter.x, 0, fighter.z)
			dust.target = dust.position
			effects.play(dust)
			falling[i] = null
	# A thrown body is drawn in flight for the whole fall, so its slam waits for
	# the end of it.
	if tick >= int(rules.combat.fall_ticks) - 1:
		if slam_wait[i] != null:
			# Heavy, and on the floor where the body is.
			var slam: Dictionary = slam_wait[i]
			slam.strength = 1.0
			slam.position = Units.point(fighter.x, 0, fighter.z) + Vector3.UP * 0.25
			effects.play(slam)
			slam_wait[i] = null
	effects.hits.floor_dust = true


## The striking end of the staff as drawn, in the match view's space.
static func staff_end(body: Node3D) -> Vector3:
	var joints: Dictionary = body.call("joints")
	var half: float = float(joints.tip) + (joints.grips as Vector2).x
	return body.transform * ((joints.staff as Transform3D) * Vector3(half, 0.0, 0.0))


static func shake(camera: Camera3D, by: Vector2) -> void:
	if camera != null:
		camera.position += camera.basis.x * by.x + camera.basis.y * by.y
