# A simple jointed body with a sword, built in code. Its front is local +x: a
# light visor, a chest plate and the toes point that way.
extends Node3D

const Shapes := preload("res://view/shapes.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const GaitDash := preload("res://view/gait_dash.gd")
const BodyPose := preload("res://view/body_pose.gd")
const DefensePose := preload("res://view/defense_pose.gd")
const Throws := preload("res://sim/throws.gd")
const Units := preload("res://view/units.gd")
const LegIk := preload("res://view/leg_ik.gd")

## An ankle this high has its sole on the floor, and a blade stays this far up.
const ANKLE: float = 0.031
const CLEAR: float = 0.08

var _height: float = 1.75
var _body: Node3D
var _hips: Node3D
var _spine: Node3D
var _head: Node3D
var _thighs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _arms: Array[MeshInstance3D] = []
var _sword: Node3D
var _blade: MeshInstance3D
var _trunk: float = 0.0
## The hand and blade of the last cut drawn, for knocking it back from there.
var _swung: Array = []
var _off_hand := Vector3.ZERO


func build(height: float, color: Color) -> void:
	_height = height
	var leg: float = height * 0.47
	_trunk = height * 0.33
	var body: Material = Shapes.material(color)
	var limb: Material = Shapes.material(color.darkened(0.35))
	var skin: Material = Shapes.material(Color(0.82, 0.68, 0.55))
	var front: Material = Shapes.material(Color(1.0, 0.95, 0.8), 0.6)
	_body = Shapes.joint(self, Vector3.ZERO)
	_hips = Shapes.joint(_body, Vector3(0.0, leg, 0.0))
	_spine = Shapes.joint(_hips, Vector3.ZERO)
	Shapes.capsule(_spine, height * 0.085, _trunk, body, Vector3(0.0, _trunk * 0.5, 0.0))
	Shapes.box(_spine, Vector3(0.04, _trunk * 0.45, height * 0.09), front,
			Vector3(height * 0.085, _trunk * 0.65, 0.0))
	var head: float = height * 0.075
	var neck: float = height - leg - _trunk - head
	Shapes.cylinder(_spine, head * 0.4, neck, skin, Vector3(0.0, _trunk + neck * 0.5 - 0.02, 0.0))
	var ball := SphereMesh.new()
	ball.radius = head
	ball.height = head * 2.0
	_head = Shapes.joint(_spine, Vector3(0.0, _trunk + neck, 0.0))
	Shapes.add(_head, ball, skin, Vector3.ZERO)
	Shapes.box(_head, Vector3(0.07, 0.05, head * 1.5), front, Vector3(head, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		var thigh: Node3D = Shapes.joint(_hips, Vector3(0.0, 0.0, side * height * 0.06))
		Shapes.capsule(thigh, height * 0.045, leg * 0.55, limb, Vector3(0.0, -leg * 0.25, 0.0))
		var shin: Node3D = Shapes.joint(thigh, Vector3(0.0, -leg * 0.5, 0.0))
		Shapes.capsule(shin, height * 0.038, leg * 0.55, limb, Vector3(0.0, -leg * 0.25, 0.0))
		var foot: Node3D = Shapes.joint(shin, Vector3(0.0, -leg * 0.48, 0.0))
		Shapes.box(foot, Vector3(height * 0.13, height * 0.035, height * 0.06), body,
				Vector3(height * 0.03, 0.0, 0.0))
		_feet.append(foot)
		_thighs.append(thigh)
		_shins.append(shin)
		# An arm is one stretched tube from shoulder to hand.
		_arms.append(Shapes.cylinder(_body, height * 0.03, 1.0, body, Vector3.ZERO))
	_sword = Shapes.joint(_body, Vector3.ZERO)
	Shapes.box(_sword, Vector3(0.24, 0.05, 0.05), limb, Vector3(-0.04, 0.0, 0.0))
	Shapes.box(_sword, Vector3(0.03, 0.14, 0.1), front, Vector3(0.09, 0.0, 0.0))
	_blade = Shapes.box(_sword, Vector3(1.0, 0.075, 0.025),
			Shapes.material(Color(0.82, 0.9, 1.0), 0.35), Vector3.ZERO)


## Each time is a tick with the fraction toward the next: the body goes by the
## action's, an attack by its own, which starts later in a jump. walking is empty,
## or says where the feet are (in this node's space), how high the hips and how
## far the trunk leans. It may also hold chest, where the opponent's is, and
## entry, the legs as they were when a move began.
func pose(fighter: Dictionary, rules: Dictionary, action_time: float, attack_time: float,
		walking: Dictionary = {}) -> void:
	var move: Dictionary = {}
	if fighter.attack != "":
		move = ViewMoves.for_body(rules.fighters[fighter.who].moves[fighter.attack])
	var shape: Dictionary = BodyPose.of(fighter.action, action_time, rules, _height)
	if walking.has("feet"):
		shape.merge(walking, true)
	# The one answer to a follow-up is a Deflect made from the stagger.
	if int(fighter.counter_tick) > 0 \
			and int(fighter.counter_tick) <= int(rules.combat.deflect_answer_ticks):
		DefensePose.up(shape, _height)
	# A finished air attack goes back to the jump's own pose.
	if not move.is_empty() and attack_time < float(move.total):
		var chest: Vector3 = walking.get("chest", Vector3.INF)
		if move.kind == "kick" and move.height == "mid" and move.direction == "up" \
				and chest != Vector3.INF:
			# Aimed from where the kick hits, up off the floor, not from where the
			# body is drawn just now.
			chest.y += position.y - float(rules.combat.up_height) / Units.METER
		var base: Dictionary = {}
		if move.kind == "kick":
			if move.direction == "air":
				# The legs start and end as the jump has them.
				_apply(shape, 1.0)
				base = {"feet": [ankle(0), ankle(1)], "hip": shape.hip, "lean": shape.lean}
			elif attack_time < float(move.start) - 1.0:
				base = walking.get("entry", {})
		shape.merge(AttackPose.at(move, attack_time, _height, base, chest), true)
		if move.kind != "kick":
			_swung = [shape.hand, (shape.blade as Vector3).normalized()]
		var rise: float = 0.0
		if move.direction == "up":
			rise = AttackPose.hop(move, rules, attack_time)
			shape.lift = float(shape.lift) + rise
			if shape.has("feet"):
				shape.feet = [(shape.feet[0] as Vector3) + Vector3.UP * rise,
						(shape.feet[1] as Vector3) + Vector3.UP * rise]
		# Toes point down only off the floor; on it they would go through.
		var off: float = float(fighter.y) / Units.METER + rise
		shape.toe = float(shape.get("toe", 0.0)) * clampf(off / 0.2, 0.0, 1.0)
	# A roll turns toward the side the fighter is moving to.
	var facing: float = Units.radians(fighter.facing)
	var sideways: float = cos(facing) * float(fighter.vz) - sin(facing) * float(fighter.vx)
	# What is left of a dash's lean and sword, over whatever pose this is.
	if not walking.has("feet"):
		shape.tilt = float(shape.get("tilt", 0.0)) + float(walking.get("tilt", 0.0))
	GaitDash.trail_sword(shape, walking.get("drag", Vector3.ZERO), _height)
	if fighter.action == "stagger" and int(fighter.parried) != 0:
		DefensePose.knocked(shape, _swung, action_time)
	elif fighter.action != "attack":
		_swung = []
	if fighter.action in [Throws.HOLD, Throws.TOSS]:
		DefensePose.grip(shape, walking.get("chest", Vector3.INF), _height)
	if walking.has("over"):
		shape.merge(walking.over, true)
	_apply(shape, -1.0 if sideways < 0.0 else 1.0)


func _apply(shape: Dictionary, spin_side: float) -> void:
	var tip: float = shape.tip
	# spin turns a lying body about its own length.
	_body.basis = Basis(Vector3.RIGHT, float(shape.spin) * spin_side) * Basis(Vector3.BACK, tip)
	_body.position = Vector3(sin(tip) * _height * 0.4, float(shape.lift), 0.0)
	# A thrown body turns about its own middle.
	if shape.has("turn"):
		_body.basis = Basis(Vector3.BACK, float(shape.turn))
		_body.position = (shape.middle as Vector3) - _body.basis * Vector3(0.0, _height * 0.5, 0.0)
	# The trunk's turn is the hips' and its own, so it leans the way its chest
	# faces; tilt and recline are the body's, whichever way it faces.
	var twist: float = shape.get("twist", 0.0)
	_hips.position = Vector3(float(shape.get("drive", 0.0)), float(shape.hip),
			float(shape.get("sway", 0.0)))
	_hips.rotation = Vector3(0.0, twist, 0.0)
	_spine.basis = _hips.basis.inverse() * Basis(Vector3.BACK, float(shape.get("recline", 0.0))) \
			* Basis(Vector3.RIGHT, float(shape.get("tilt", 0.0))) \
			* Basis(Vector3.UP, twist + float(shape.yaw)) * Basis(Vector3.BACK, -float(shape.lean))
	# The head turns back to the front as far as a neck goes, and lets go as the
	# back comes round, so that it never whips from one shoulder to the other.
	var turned: float = wrapf(twist + float(shape.yaw), -PI, PI)
	var neck: float = minf(absf(turned), 1.2 * clampf((PI - absf(turned)) / 0.9, 0.0, 1.0))
	_head.rotation.y = -signf(turned) * neck * float(shape.get("look", 0.0))
	for i: int in 2:
		if shape.has("feet"):
			_reach(i, shape.feet[i], _knee_way(i, shape.feet[i], shape.get("kneeup", 0.0)))
			_feet[i].basis *= Basis(Vector3.UP, float(shape.get("pivot" if i == 0 else "turn1", 0.0)))
			if i == 0:
				_feet[i].basis *= Basis(Vector3.BACK, -1.2 * float(shape.get("toe", 0.0)))
			continue
		var bend: Vector2 = shape.legs[i]
		_thighs[i].rotation = Vector3(0.0, 0.0, bend.x)
		_shins[i].rotation = Vector3(0.0, 0.0, bend.y)
		# The sole stays level with the body's feet, so toes do not dig in.
		_feet[i].rotation = Vector3(0.0, 0.0, -(bend.x + bend.y))
		# A bent stance that would sink a foot stands on the floor instead.
		var at: Vector3 = ankle(i)
		if is_zero_approx(float(shape.tip)) and not shape.has("turn") and at.y < ANKLE - position.y:
			at.y = ANKLE - position.y
			_reach(i, at, _knee_way(i, at, 0.0))
	var hand: Vector3 = shape.hand
	var direction: Vector3 = (shape.blade as Vector3).normalized()
	var length: float = shape.length
	direction = _above_floor(hand, direction, 0.1 + length)
	var upward: Vector3 = Vector3.UP if absf(direction.y) < 0.95 else Vector3.RIGHT
	var side: Vector3 = direction.cross(upward).normalized()
	_sword.transform = Transform3D(Basis(direction, side.cross(direction), side), hand)
	_blade.scale.x = length
	_blade.position.x = 0.1 + length * 0.5
	var trunk: Transform3D = _hips.transform * _spine.transform
	for i: int in 2:
		var sign_of: float = -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = trunk * Vector3(0.0, _trunk * 0.85, sign_of * _height * 0.11)
		# The second hand holds the hilt a little behind the first.
		var grip: Vector3 = hand - direction * (0.09 if i == 0 else 0.0)
		# The free hand may leave the hilt, to steady a low kick.
		if i == 0:
			grip = grip.lerp(shape.get("off_hand", grip), shape.get("balance", 0.0))
			_off_hand = grip
		_stretch(_arms[i], shoulder, grip)


## The pelvis, the top of the chest and the head, in this node's space.
func trunk_points() -> Array[Vector3]:
	var hips: Transform3D = _body.transform * _hips.transform
	var spine: Transform3D = hips * _spine.transform
	return [hips.origin, spine * Vector3(0.0, _height * 0.33, 0.0),
			spine * Vector3(0.0, _height * 0.455, 0.0)]


## Where the free hand is, in the body's space.
func off_hand() -> Vector3:
	return _off_hand


## The blade, a box one meter long before it is stretched.
func blade() -> Node3D:
	return _blade


func kicking_foot() -> Node3D:
	return _feet[1]


## Where a knee is, in this node's space.
func knee(i: int) -> Vector3:
	return (_body.transform * _hips.transform * _thighs[i].transform * _shins[i].transform).origin


# The blade's direction, lifted as far as its point needs to clear the floor.
# Takes and returns directions in the body's space.
func _above_floor(hand: Vector3, direction: Vector3, reach: float) -> Vector3:
	var held: Vector3 = _body.transform * hand
	var way: Vector3 = _body.basis * direction
	var lowest: float = CLEAR - position.y
	if held.y + way.y * reach >= lowest:
		return direction
	var rise: float = clampf((lowest - held.y) / reach, -1.0, 1.0)
	var flat := Vector2(way.x, way.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector2.RIGHT
	flat *= sqrt(1.0 - rise * rise)
	return _body.basis.inverse() * Vector3(flat.x, rise, flat.y)


## Where the sword points, in this node's space.
func blade_direction() -> Vector3:
	return (_body.transform * _sword.transform).basis.x.normalized()


# Which way a knee points: as a hinge across the hips folds it, so that it turns
# with them and never flips as the foot rises; up leans it toward the sky.
func _knee_way(i: int, target: Vector3, up: float) -> Vector3:
	var hips: Transform3D = _body.transform * _hips.transform
	var leg: Vector3 = target - hips * _thighs[i].position
	var hinge: Vector3 = hips.basis.z.normalized()
	var along: Vector3 = leg.normalized()
	# A leg held out along the hinge has no fold of its own: its knee goes up.
	var way: Vector3 = hinge.cross(along) + Vector3.UP * pow(hinge.dot(along), 2.0)
	return way + Vector3.UP * up * 2.0


# Puts an ankle at a point of this node's space, knee toward pole, sole level.
func _reach(i: int, target: Vector3, pole: Vector3) -> void:
	var hips: Transform3D = _body.transform * _hips.transform
	LegIk.solve(_thighs[i], _shins[i], hips.affine_inverse() * target, hips.basis.inverse() * pole)
	_feet[i].basis = (hips.basis * _thighs[i].basis * _shins[i].basis).inverse()


## Where an ankle is, in this node's space.
func ankle(i: int) -> Vector3:
	return (_body.transform * _hips.transform * _thighs[i].transform * _shins[i].transform
			* _feet[i].transform).origin


static func _stretch(tube: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var span: Vector3 = to - from
	var length: float = maxf(span.length(), 0.01)
	# Where the two ends all but meet there is no direction to take.
	var up: Vector3 = span.normalized() if span.length() > 0.001 else Vector3.UP
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	tube.transform = Transform3D(Basis(side, up * length, side.cross(up)), (from + to) * 0.5)


## Where the last pose put every part, in this node's space, for a model to copy.
## Index 0 is the left side. sword has the blade along its x, its origin in the
## main hand and the point tip meters away.
func joints() -> Dictionary:
	var hips: Transform3D = _body.transform * _hips.transform
	var out: Dictionary = {"body": _body.transform, "hips": hips,
			"trunk": hips * _spine.transform, "head": hips * _spine.transform * _head.transform,
			"sword": _body.transform * _sword.transform, "tip": 0.1 + _blade.scale.x,
			"off_hand": _body.transform * (_arms[0].transform * Vector3(0.0, 0.5, 0.0)),
			"legs": [], "knees": [knee(0), knee(1)], "ankles": [ankle(0), ankle(1)], "feet": []}
	for i: int in 2:
		out.legs.append(hips * _thighs[i].position)
		out.feet.append((hips * _thighs[i].transform * _shins[i].transform * _feet[i].transform).basis)
	return out
