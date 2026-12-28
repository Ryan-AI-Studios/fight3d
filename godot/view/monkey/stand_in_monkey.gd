# The staff fighter's stand-in: short, wide in the shoulders and long in the
# arm, with a tail and a staff that both hands slide along.
extends "res://view/monkey/monkey_ground.gd"

const Gait := preload("res://view/gait.gd")
const Travel := preload("res://view/monkey/monkey_travel.gd")
const MonkeyPose := preload("res://view/monkey/monkey_pose.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")
const MonkeyEnergy := preload("res://view/monkey/monkey_energy.gd")
const Tail := preload("res://view/monkey/tail.gd")

const SHOULDER: float = 0.155
const ARM: float = 0.66
const TAIL_LONG: float = 1.0
const TAIL_PARTS: int = 8
const TAIL_THICK: float = 0.035

var _staff: Node3D
## Left and right, at the arms' ends; claws show when the left is free.
var _hands: Array[Node3D] = []
var _claws: Array[MeshInstance3D] = []
var _tail: Array[MeshInstance3D] = []
var _forearms: Array[MeshInstance3D] = []
var _elbows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _shoulders: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _tail_points: Array[Vector3] = []
var _jade := MonkeyEnergy.Jade.new()
## What the trail of a blow without the staff follows: a foot or the free hand.
var _striker_root: Node3D
var _striker: Node3D
var _by: String = "staff"
var _rules: Dictionary
## The staff's middle and both hands' places on it, as last posed.
var _middle := Vector3.ZERO
var _grips := Vector2.ZERO
var _free: float = 0.0
var _tail_shape := Vector3.ZERO
## How far the back is rounded into a ball, from 0 to 1.
var _tuck: float = 0.0
## Riding the grown staff, with none in his hands.
var _rides: bool = false


func build(height: float, color: Color) -> void:
	super(height, color)
	# Narrow legs apart and a wide chest, unlike the swordsman's.
	var paint: Material = Shapes.material(color)
	var limb: Material = Shapes.material(color.darkened(0.35))
	Shapes.box(_spine, Vector3(height * 0.15, height * 0.09, height * 0.3), paint,
			Vector3(0.0, _trunk * 0.82, 0.0))
	# Round ears and a muzzle.
	for side: float in [-1.0, 1.0]:
		Shapes.box(_head, Vector3(height * 0.03, height * 0.06, height * 0.05), limb,
				Vector3(0.0, height * 0.01, side * height * 0.085))
	Shapes.box(_head, Vector3(height * 0.05, height * 0.04, height * 0.07), limb,
			Vector3(height * 0.07, -height * 0.035, 0.0))
	for i: int in 2:
		_forearms.append(Shapes.cylinder(_body, height * 0.027, 1.0, limb, Vector3.ZERO))
		var hand: Node3D = Shapes.joint(_body, Vector3.ZERO)
		Shapes.box(hand, Vector3(0.08, 0.06, 0.07), limb, Vector3.ZERO)
		_hands.append(hand)
	for side: float in [-1.0, 0.0, 1.0]:
		var claw: MeshInstance3D = Shapes.box(_hands[0], Vector3(0.09, 0.012, 0.012), _jade.paint,
				Vector3(0.07, 0.0, side * 0.025))
		_claws.append(claw)
	_sword.visible = false
	_staff = Shapes.joint(_body, Vector3.ZERO)
	var wood: Material = Shapes.material(Color(0.36, 0.24, 0.14))
	var rod: MeshInstance3D = Shapes.cylinder(_staff, 0.022, MonkeyPose.STAFF, wood, Vector3.ZERO)
	rod.rotation.z = -PI * 0.5
	for side: float in [-1.0, 1.0]:
		var cap: MeshInstance3D = Shapes.cylinder(_staff, 0.028, 0.09, _jade.paint,
				Vector3(side * (MonkeyPose.HALF - 0.045), 0.0, 0.0))
		cap.rotation.z = -PI * 0.5
	# The trail follows the outer part of the staff, past the hand.
	_blade = Shapes.box(_staff, Vector3(1.0, 0.01, 0.01), wood, Vector3.ZERO)
	_blade.transparency = 1.0
	for i: int in TAIL_PARTS:
		_tail.append(Shapes.cylinder(self, TAIL_THICK * (1.0 - 0.5 * i / TAIL_PARTS), 1.0, limb,
				Vector3.ZERO))
	_striker_root = Shapes.joint(self, Vector3.ZERO)
	_striker = Shapes.joint(_striker_root, Vector3.ZERO)


# The walk is drawn about Itsuki's stance, so each foot, the hips and the lean
# are moved by how his guard differs from it.
func _stance(walking: Dictionary) -> Dictionary:
	var out: Dictionary = walking.duplicate()
	if out.has("entry"):
		out.entry = _crouched(out.entry)
	return _crouched(out) if out.has("feet") else out


func _crouched(legs: Dictionary) -> Dictionary:
	var guard: Dictionary = MonkeyPose.guard(0.0)
	var scale: float = _height / MonkeyPose.TALL
	var out: Dictionary = legs.duplicate()
	var feet: Array[Vector3] = []
	for i: int in 2:
		var rest := Vector3(Gait.REST[i].x, 0.031, Gait.REST[i].y)
		feet.append((legs.feet[i] as Vector3) + (guard.feet[i] as Vector3) * scale - rest)
		feet[i].y = (legs.feet[i] as Vector3).y
	out.feet = feet
	out.hip = float(legs.hip) + float(guard.hip) * scale - Gait.STAND_HIP
	out.lean = float(legs.lean) + float(guard.lean) - Gait.STAND_LEAN
	return out


# His leaps are drawn as high as their own flight has them, not only as high as
# the rules lift him.
func _rise(shape: Dictionary, move: Dictionary, rules: Dictionary, time: float) -> float:
	if not Travel.FLIGHTS.has(move.name):
		return super(shape, move, rules, time)
	var off: float = Travel.offset(move, rules, time)
	Travel.fly(shape, move, time, off, position.y)
	return off


func pose(fighter: Dictionary, rules: Dictionary, action_time: float, attack_time: float,
		walking: Dictionary = {}) -> void:
	# The last frame of a move on the floor keeps its last pose: without one his
	# legs would flick to another stance for that frame.
	if fighter.attack != "":
		var move: Dictionary = rules.fighters[fighter.who].moves[fighter.attack]
		if move.direction != "air":
			attack_time = minf(attack_time, float(move.total) - 0.01)
	super(fighter, rules, action_time, attack_time, walking)
	_jade.show(fighter, rules, get_process_delta_time())


func _shape_of(action: String, time: float, rules: Dictionary) -> Dictionary:
	_by = "staff"
	_rules = rules
	return MonkeyPose.of(action, time, rules, _height)


# He has no sword, and his Energy bends nothing: neither is eased into.
func _ease(_shape: Dictionary, _fighter: Dictionary, _rules_now: Dictionary, _time: float,
		_move: Dictionary) -> void:
	pass


# The one struck by an Ultimate's scene is posed there as a swordsman: he keeps
# his own stagger and staff, and takes only what the scene does to the body.
func _over(shape: Dictionary, over: Dictionary, rules: Dictionary) -> void:
	var laid: Dictionary = over.duplicate()
	if laid.has("hand") and not laid.has("monkey"):
		shape.clear()
		shape.merge(_shape_of("stagger", 8.0, rules), true)
		for key: String in ["hand", "blade", "length", "off_hand", "balance"]:
			laid.erase(key)
		if laid.has("slack"):
			shape.off_hand = Vector3(0.15, _height * 0.32, -0.28)
	shape.merge(laid, true)


func _attack_shape(move: Dictionary, time: float, base: Dictionary,
		chest: Vector3) -> Dictionary:
	_by = MonkeyStrike.by(move)
	# His hands aim from where the flight will have the body.
	if Travel.FLIGHTS.has(move.name) and chest != Vector3.INF:
		chest.y -= Travel.offset(move, _rules, time)
	return MonkeyEnergy.at(move, time, _height, base, chest)


func _hold(shape: Dictionary) -> void:
	_head.scale = Vector3.ONE
	_tuck = shape.get("tuck", 0.0)
	_rides = shape.get("rides", false)
	if shape.get("grounded", false):
		_ground(shape)
	var along: Vector3 = (shape.blade as Vector3).normalized()
	var grip: float = shape.get("grip", -0.3)
	var hand: Vector3 = shape.hand
	# Neither end goes under the floor.
	along = _above_floor(hand, along, MonkeyPose.HALF - grip)
	along = -_above_floor(hand, -along, MonkeyPose.HALF + grip)
	_middle = hand - along * grip
	_grips = Vector2(grip, shape.get("grip2", 0.1))
	_free = shape.get("balance", 0.0)
	var upward: Vector3 = Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT
	var side: Vector3 = along.cross(upward).normalized()
	var turned := Basis(along, side.cross(along), side)
	_staff.transform = Transform3D(turned.scaled(Vector3.ONE * 0.001) if _rides else turned, _middle)
	# The joints' "sword": the staff from the right palm.
	_sword.transform = Transform3D(turned, hand)
	_blade.scale.x = MonkeyPose.HALF - grip
	_blade.position.x = grip + (MonkeyPose.HALF - grip) * 0.5
	var trunk: Transform3D = _hips.transform * _spine.transform
	var claw := Vector3.ZERO
	for i: int in 2:
		var sign_of: float = -1.0 if i == 0 else 1.0
		var shoulder: Vector3 = trunk * Vector3(0.0, _trunk * 0.85, sign_of * _height * SHOULDER)
		_shoulders[i] = shoulder
		var at: Vector3 = hand
		if i == 0:
			at = _middle + along * _grips.y
			at = at.lerp(shape.get("off_hand", at), _free)
			at = shoulder + (at - shoulder).limit_length(ARM)
			_off_hand = at
			claw = at
		# The elbow hangs out and down, and straightens as the arm reaches.
		var to_hand: Vector3 = at - shoulder
		var way: Vector3 = to_hand.normalized()
		var hang := Vector3(-0.3, -0.7, sign_of * 0.65)
		hang = (hang - way * hang.dot(way)).normalized()
		var bent: float = sqrt(maxf(ARM * ARM * 0.25 - to_hand.length_squared() * 0.25, 0.0))
		_elbows[i] = shoulder + to_hand * 0.5 + hang * bent
		_stretch(_arms[i], shoulder, _elbows[i])
		_stretch(_forearms[i], _elbows[i], at)
		var across: Vector3 = way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK).normalized()
		_hands[i].transform = Transform3D(Basis(way, across.cross(way), across), at)
	for nail: MeshInstance3D in _claws:
		# Not by hiding: a finished model hides the whole stand-in.
		nail.transparency = 0.0 if _by == "claw" else 1.0
	_head.rotation.y += float(shape.get("glance", 0.0))
	_tail_shape = shape.get("tail", Vector3(-0.3, 0.0, 1.5))
	_wag()
	_point_striker(claw, trunk)


func _wag() -> void:
	var hips: Transform3D = _body.transform * _hips.transform
	_tail_points = Tail.points(hips * Vector3(-_height * 0.07, 0.02, 0.0), hips.basis, _tail_shape,
			TAIL_LONG, TAIL_PARTS, -position.y, TAIL_THICK)
	for i: int in TAIL_PARTS:
		_stretch(_tail[i], _tail_points[i], _tail_points[i + 1])


func _point_striker(claw: Vector3, trunk: Transform3D) -> void:
	var at: Transform3D = _body.transform * _feet[1].get_parent().get_parent().get_parent().transform \
			* _feet[1].get_parent().get_parent().transform * _feet[1].get_parent().transform \
			* _feet[1].transform
	if _by == "claw":
		var shoulder: Vector3 = trunk * Vector3(0.0, _trunk * 0.85, -_height * SHOULDER)
		var along: Vector3 = (claw - shoulder).normalized()
		var upward: Vector3 = Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT
		var side: Vector3 = along.cross(upward).normalized()
		at = _body.transform * Transform3D(Basis(along, side.cross(along), side), claw)
	_striker_root.transform = at


func kicking_foot() -> Node3D:
	return _striker


## The parts that strike in a move, as pairs of points in the match's space.
func strikers(move: Dictionary) -> Array:
	var parts: Array = []
	var by: String = MonkeyStrike.by(move)
	var place: Transform3D = transform * _body.transform
	match by:
		"claw":
			var along: Vector3 = (_off_hand - _elbows[0]).normalized()
			parts.append([place * _elbows[0], place * (_off_hand + along * 0.1)])
		"body":
			var trunk: Array[Vector3] = trunk_points()
			parts.append([transform * trunk[0], transform * trunk[1]])
		"foot", "feet":
			for i: int in ([0, 1] if by == "feet" else [1]):
				var foot: Vector3 = ankle(i)
				var way: Basis = (_body.transform * _hips.transform * _thighs[i].transform
						* _shins[i].transform * _feet[i].transform).basis
				parts.append([transform * foot, transform * (foot + way.x.normalized() * 0.14)])
				parts.append([transform * knee(i), transform * foot])
		_:
			var along: Vector3 = _staff.basis.x.normalized() * MonkeyPose.HALF
			parts.append([place * (_middle - along), place * (_middle + along)])
	return parts


## As the stand-in's, with where the staff, both palms and the tail are.
func joints() -> Dictionary:
	var out: Dictionary = super()
	out.tip = MonkeyPose.HALF - _grips.x
	out.off_hand = _body.transform * _off_hand
	out.elbows = [_body.transform * _elbows[0], _body.transform * _elbows[1]]
	out.staff = _body.transform * Transform3D(_staff.basis, _middle)
	out.shoulders = [_body.transform * _shoulders[0], _body.transform * _shoulders[1]]
	out.grips = _grips
	out.free = _free
	out.tail = _tail_shape
	out.tuck = _tuck
	out.jade = _jade.level
	out.rides = _rides
	return out


## The tail's points in this node's space, for tests.
func tail_points() -> Array[Vector3]:
	return _tail_points
