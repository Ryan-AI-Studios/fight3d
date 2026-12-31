# The spot of a blow on the finished figures: where what strikes comes nearest
# the body struck, or goes deepest into it, as both are drawn. A side without its
# art is read from its stand-in, as contact_point.gd has it.
extends RefCounted

const ContactPoint := preload("res://view/contact_point.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")

const SIDES: Array[String] = ["Left", "Right"]
## Meters from the near end of the sword's marked blade back to its pommel.
const POMMEL: float = 0.28
## The drawn figure as bone to bone, and how thick it is there.
const FIGURE: Array = [["Hips", "Spine", 0.15], ["Spine", "UpperChest", 0.15], ["UpperChest", "Neck", 0.12],
	["Neck", "Head", 0.09], ["Head", "Head", 0.13],
	["LeftUpperLeg", "LeftLowerLeg", 0.09], ["RightUpperLeg", "RightLowerLeg", 0.09],
	["LeftLowerLeg", "LeftFoot", 0.06], ["RightLowerLeg", "RightFoot", 0.06],
	["LeftUpperArm", "LeftLowerArm", 0.05], ["RightUpperArm", "RightLowerArm", 0.05],
	["LeftLowerArm", "LeftHand", 0.05], ["RightLowerArm", "RightHand", 0.05]]


## Where a waiting blow shows. blades holds each fighter's weapon markers. A kick
## on a guard is settled here for good when the kicking leg is a finished one.
static func place(view: Node3D, event: Dictionary, move: Dictionary, blades: Array) -> Vector3:
	var who: int = event.who
	var striker: Node3D = view.call("model", who)
	var struck: Node3D = view.call("model", 1 - who)
	var body: Node3D = view.call("body", who)
	var parts: Array = ContactPoint.weapon(body, move)
	if striker != null:
		parts = _striking(view, striker, body, move, parts, blades[who])
		if int(event.get("guarded", 0)) == 2:
			event.guarded = 0
			return _on_guard(event.position, parts, _line(view, blades[1 - who]))
	if struck != null:
		return nearest(event.position, parts, _figure(view, struck))
	var target: Array = ContactPoint.skeleton(view.call("body", 1 - who))
	return ContactPoint.place(event.position, parts, target)


## The spot on a figure of [from, to, thickness] parts that the [from, to]
## striking parts come nearest to, or aim when there is nothing to measure.
static func nearest(aim: Vector3, striking: Array, figure: Array) -> Vector3:
	var best: Vector3 = aim
	var least: float = INF
	for part: Array in striking:
		for limb: Array in figure:
			var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
					part[0], part[1], limb[0], limb[1])
			var far: float = pair[0].distance_to(pair[1]) - float(limb[2])
			if far < least:
				least = far
				best = pair[1] + (pair[0] - pair[1]).limit_length(limb[2])
	return best


# The same parts as the stand-in's, read off the finished figure. The staff stays
# where the stand-in has it: it is drawn there.
static func _striking(view: Node3D, model: Node3D, body: Node3D, move: Dictionary, parts: Array,
		blade: Array) -> Array:
	var by: String = "foot" if move.kind == "kick" else "blade"
	if body.has_method("strikers"):
		by = MonkeyStrike.by(move)
	# A close strike lands with the elbow, the knee or the end of the weapon.
	if move.has("close") and move.close != "butt":
		by = move.close
	var found: Array = []
	match by:
		"blade":
			return [_line(view, blade)]
		"foot", "feet":
			var sides: Array[String] = [_side(view, model, "Foot", parts[0][0])]
			if by == "feet":
				sides = SIDES
			for side: String in sides:
				_join(view, model, found, side + "LowerLeg", side + "Foot")
				_join(view, model, found, side + "Foot", side + "Toes")
		"claw":
			var side: String = _side(view, model, "Hand", parts[0][1])
			_join(view, model, found, side + "LowerArm", side + "Hand")
		"elbow":
			var hand: Vector3 = body.transform * (body.call("joints").off_hand as Vector3)
			var side: String = _side(view, model, "Hand", hand)
			_point(view, model, found, side + "LowerArm")
		"knee":
			var knee: Vector3 = body.transform * (body.call("knee", 1) as Vector3)
			_point(view, model, found, _side(view, model, "LowerLeg", knee) + "LowerLeg")
		"pommel":
			# Behind the hand, as far again as the sword's grip is long.
			var line: Array = _line(view, blade)
			var end: Vector3 = line[0] + (line[0] - line[1]).normalized() * POMMEL
			found.append([line[0], end])
		"body":
			_join(view, model, found, "Hips", "Spine")
			_join(view, model, found, "Spine", "UpperChest")
	return parts if found.is_empty() else found


static func _point(view: Node3D, model: Node3D, parts: Array, bone: String) -> void:
	var at: Vector3 = _bone(view, model, bone)
	if at.is_finite():
		parts.append([at, at + Vector3.UP * 0.01])


# On the guarding weapon, where the kicking leg comes nearest it.
static func _on_guard(aim: Vector3, striking: Array, guard: Array) -> Vector3:
	var best: Vector3 = aim
	var least: float = INF
	for part: Array in striking:
		var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				guard[0], guard[1], part[0], part[1])
		if pair[0].distance_to(pair[1]) < least:
			least = pair[0].distance_to(pair[1])
			best = pair[0]
	return best


static func _line(view: Node3D, markers: Array) -> Array:
	return [view.to_local((markers[0] as Node3D).global_position),
			view.to_local((markers[1] as Node3D).global_position)]


static func _figure(view: Node3D, model: Node3D) -> Array:
	var figure: Array = []
	for limb: Array in FIGURE:
		var from: Vector3 = _bone(view, model, limb[0])
		var to: Vector3 = _bone(view, model, limb[1])
		if from.is_finite() and to.is_finite():
			# A part that is one bone, the head, stands up from it.
			figure.append([from, to + Vector3.UP * (0.08 if limb[0] == limb[1] else 0.0), limb[2]])
	return figure


static func _join(view: Node3D, model: Node3D, parts: Array, from: String, to: String) -> void:
	var a: Vector3 = _bone(view, model, from)
	var b: Vector3 = _bone(view, model, to)
	if a.is_finite() and b.is_finite():
		parts.append([a, b])


# The side whose bone is nearest to where the stand-in strikes.
static func _side(view: Node3D, model: Node3D, bone: String, point: Vector3) -> String:
	var left: float = _bone(view, model, "Left" + bone).distance_to(point)
	return SIDES[0] if left <= _bone(view, model, "Right" + bone).distance_to(point) else SIDES[1]


static func _bone(view: Node3D, model: Node3D, name: String) -> Vector3:
	var skeleton: Skeleton3D = model.get("skeleton")
	var id: int = skeleton.find_bone(name)
	if id < 0:
		return Vector3.INF
	return view.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(id).origin)
