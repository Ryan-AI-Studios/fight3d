# A simple jointed body with a sword, built in code. Its front is local +x: a
# light visor, a chest plate and the toes point that way.
extends "res://view/stand_parts.gd"

const Recoil := preload("res://view/recoil.gd")
const Shapes := preload("res://view/shapes.gd")
const Attacks := preload("res://sim/attacks.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const GaitDash := preload("res://view/gait_dash.gd")
const BodyPose := preload("res://view/body_pose.gd")
const DefensePose := preload("res://view/defense_pose.gd")
const Throws := preload("res://sim/throws.gd")
const Units := preload("res://view/units.gd")
const Cast := preload("res://view/cast_pose.gd")
const Recover := preload("res://view/recover_pose.gd")

var _open: float = 0.0
## What was last drawn of a throw, for easing out of it when a blow lands.
var _thrown: Dictionary = {}
## For easing out of held poses.
var _held: Dictionary = {}
var _throwing: bool = false

func build(height: float, color: Color) -> void:
	_height = height
	var leg: float = height * 0.47
	_trunk = height * 0.33
	var body: Material = Shapes.material(color)
	var limb: Material = Shapes.material(color.darkened(0.35))
	var skin: Material = Shapes.material(Color(0.82, 0.68, 0.55))
	var front: Material = Shapes.material(Color(0.74, 0.7, 0.6), 0.2)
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
			Shapes.material(Color(0.62, 0.69, 0.78), 0.15), Vector3.ZERO)


## Each time is a tick with the fraction toward the next: the body goes by the
## action's, an attack by its own, which starts later in a jump. walking is empty,
## or says where the feet are (in this node's space), how high the hips and how
## far the trunk leans. It may also hold chest, where the opponent's is, and
## entry, the legs as they were when a move began.
func pose(fighter: Dictionary, rules: Dictionary, action_time: float, attack_time: float,
		walking: Dictionary = {}) -> void:
	walking = _stance(walking)
	var move: Dictionary = {}
	if fighter.attack != "":
		move = preload("res://view/reach_in.gd").told(ViewMoves.for_body(Attacks.move_of(fighter, rules)), fighter, rules, walking)
	var shape: Dictionary = _shape_of(fighter.action, action_time, rules)
	if walking.has("feet"):
		shape.merge(walking, true)
	Recoil.into(shape, fighter, action_time, _height, rules, _shape_of)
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
		shape.merge(_attack_shape(move, attack_time, base, chest), true)
		if move.kind != "kick":
			_swung = [shape.hand, (shape.blade as Vector3).normalized()]
		var rise: float = 0.0
		if move.direction == "up":
			rise = _rise(shape, move, rules, attack_time)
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
	_ease(shape, fighter, rules, action_time, move if attack_time < float(move.get("total", 0)) else {})
	if walking.has("over"):
		_over(shape, walking.over, rules)
	_apply(shape, -1.0 if sideways < 0.0 else 1.0)


# The six a fighter of another build and weapon makes its own, with _hold.
# A sword's way out of a held pose and of a throw. move is the attack still being
# made, or {}.
func _ease(shape: Dictionary, fighter: Dictionary, rules: Dictionary, action_time: float,
		move: Dictionary) -> void:
	Recover.ease(shape, fighter, rules, action_time, _height, _held)
	_throwing = move.has("cast")
	Cast.settle(shape, _thrown, move, fighter.action, action_time)


# What a scene or a throw lays over the pose.
func _over(shape: Dictionary, over: Dictionary, _rules: Dictionary) -> void:
	shape.merge(over, true)


# An up move leaves the floor. Returns how much higher it is drawn for that.
func _rise(shape: Dictionary, move: Dictionary, rules: Dictionary, time: float) -> float:
	var rise: float = AttackPose.hop(move, rules, time)
	shape.lift = float(shape.lift) + rise
	if shape.has("feet"):
		shape.feet = [(shape.feet[0] as Vector3) + Vector3.UP * rise,
				(shape.feet[1] as Vector3) + Vector3.UP * rise]
	return rise



# The legs as walking has them are drawn for this build's stance.
func _stance(walking: Dictionary) -> Dictionary:
	return walking

func _shape_of(action: String, time: float, rules: Dictionary) -> Dictionary:
	return BodyPose.of(action, time, rules, _height)


func _attack_shape(move: Dictionary, time: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	return AttackPose.at(move, time, _height, base, preload("res://view/reach_in.gd").chest(_held, move, time, chest)) if not move.has("close") else preload("res://view/close_pose.gd").at(
			move, time, _height, AttackPose.guard(_height), AttackPose.contact(move, _height, preload("res://view/reach_in.gd").chest(_held, move, time, preload("res://view/close_pose.gd").kept(_held, move, time, chest))))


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
	# Down with a positive nod, as only a scene asks.
	_head.rotation.z = -float(shape.get("nod", 0.0))
	var footing: float = shape.get("footing", 1.0)
	for i: int in 2:
		if shape.has("feet") and footing >= 1.0:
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
		if footing < 1.0:
			var there: Vector3 = ankle(i).lerp(shape.feet[i], footing)
			_reach(i, there, _knee_way(i, there, 0.0))
		if shape.has("pinned"):
			var held: Vector3 = ankle(i).lerp(shape.pinned[i], shape.pinned_by)
			_reach(i, held, _knee_way(i, held, 0.0))
			continue
		# A bent stance that would sink a foot stands on the floor instead.
		var at: Vector3 = ankle(i)
		if is_zero_approx(float(shape.tip)) and not shape.has("turn") and at.y < ANKLE - position.y:
			at.y = ANKLE - position.y
			_reach(i, at, _knee_way(i, at, 0.0))
	_hold(shape)


# The weapon where the pose has it, and both arms to it.
func _hold(shape: Dictionary) -> void:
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
			_open = shape.get("palm_open", 0.0)
		_stretch(_arms[i], shoulder, grip)


## The free hand in the world.
func palm() -> Vector3:
	return global_transform * (_body.transform * _off_hand)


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


## Where the sword points, in this node's space.
func blade_direction() -> Vector3:
	return (_body.transform * _sword.transform).basis.x.normalized()


## Where the last pose put every part, in this node's space, for a model to copy.
## Index 0 is the left side. sword has the blade along its x, its origin in the
## main hand and the point tip meters away.
func joints() -> Dictionary:
	var hips: Transform3D = _body.transform * _hips.transform
	var out: Dictionary = {"body": _body.transform, "hips": hips,
			"trunk": hips * _spine.transform, "head": hips * _spine.transform * _head.transform,
			"sword": _body.transform * _sword.transform, "tip": 0.1 + _blade.scale.x,
			"off_hand": _body.transform * (_arms[0].transform * Vector3(0.0, 0.5, 0.0)),
			"open": _open, "thrown": _throwing or not _thrown.is_empty(),
			"legs": [], "knees": [knee(0), knee(1)], "ankles": [ankle(0), ankle(1)], "feet": []}
	for i: int in 2:
		out.legs.append(hips * _thighs[i].position)
		out.feet.append((hips * _thighs[i].transform * _shins[i].transform * _feet[i].transform).basis)
	return out
