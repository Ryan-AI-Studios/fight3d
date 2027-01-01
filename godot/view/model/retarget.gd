# Carries a stand-in's pose onto a humanoid skeleton, at the model's own limb lengths. The
# stand-in decides where hips, chest, head, feet, hands and the sword's point are; knees go its
# way and elbows hang down and out. The sword is one length, so a longer reach comes from the body.
extends RefCounted

const SwordPlan := preload("res://view/model/sword_plan.gd")
const Rig := preload("res://view/model/rig.gd")
const Reach := preload("res://view/model/reach.gd")
const Arms := preload("res://view/model/arms.gd")
const Clear := preload("res://view/model/clear.gd")
const OffHand := preload("res://view/model/off_hand.gd")
const Wrist := preload("res://view/model/wrist.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const Lying := preload("res://view/model/lying.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const Lunge := preload("res://view/model/lunge.gd")

## From the hand to the point, in every move.
const LENGTH: float = 1.1
## A knee's bone stays this far above the floor.
const KNEE: float = 0.06
## The point and the body stay this far above the floor.
const POINT_FLOOR: float = 0.04
## States in which a fighter has only the main hand on the sword.
const LOOSE: Array[String] = ["stagger", "launched", "fall", "lie", "roll"]
## The most the edge turns about the blade in one pose, in radians.
const EDGE_TURN: float = 0.45
## Ticks over which the sword's freedom comes and goes round a move's live ticks.
const RAMP: float = 5.0

## An ankle this high has the stand-in's sole on the floor.
const STAND_ANKLE: float = 0.031
## How far behind the main hand the second one grips.
const GRIP: float = 0.135
## The stand-in's second hand sits this far behind its first.
const MIRROR := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))

var rig: Rig
## How the weapon lies in the right hand's socket, in the socket bone's space.
var held: Basis
var arms: Arms
## Where the main hand and the point are, and which way the edge faces.
var grip: Vector3
var point: Vector3
## How far the point is from one blade's length past the hand, in meters; 0 in a kick.
var missing: float = 0.0
var off_hand := OffHand.new()
var wrist := Wrist.new()
var _time: float = -1.0
var _state: String = ""
var lunge := Lunge.new()
var _kicking: bool = false
var _attacking: bool = false
var _step: float = 1.0
## How much the sword may stray from its asked line now: 0 on live ticks.
var _give: float = 0.0
## How much of the lying pose was eased in, from 0 to 1.
var lying: float = 0.0
var edge: Vector3 = Vector3.DOWN
## The edge as the sword is held, turned as far as the wrist needed.
var blade_edge: Vector3 = Vector3.DOWN
var _height: float
# What the hips are raised by, for the model's longer legs.
var _lift: float
var _sole: float
var _last_tip: Vector3 = Vector3.INF


func _init(found: Rig, stand_height: float, hold: Basis, fingers: Dictionary) -> void:
	rig = found
	held = hold
	arms = Arms.new(found, fingers)
	_height = stand_height
	var model_leg: float = rig.rest("LeftUpperLeg").distance_to(rig.rest("LeftLowerLeg")) \
			+ rig.rest("LeftLowerLeg").distance_to(rig.rest("LeftFoot"))
	_sole = rig.rest("LeftFoot").y
	_lift = _sole - STAND_ANKLE + 0.94 * (model_leg - stand_height * 0.47 * 0.98)


## Holds this fighter's elbows to a person's range, clear of the model's own trunk.
func mind_elbows() -> void:
	arms.minded = SwordElbow.new()
	arms.minded.measure(rig)
	wrist.plan.arms = Vector2(rig.rest("RightUpperArm").distance_to(rig.rest("RightLowerArm")),
			rig.rest("RightLowerArm").distance_to(rig.rest("RightHand")))


## Tells the next apply() the fighter's action and its ticks, the attack made or {},
## the time in ticks, to ease changes by, and the opponent's chest, aimed at.
func state(action: String, action_time: float, move: Dictionary, time: float,
		attack_time: float = 0.0, chest: Vector3 = Vector3.INF) -> void:
	# A kick steps into nothing, and neither does a throw.
	lunge.at({} if move.has("cast") else move, attack_time,
			Vector3.INF if move.is_empty() or move.has("cast") or move.kind == "kick" \
			else AttackPose.contact(move, _height, lunge.settled(move, attack_time, chest)), time)
	_state = action
	_kicking = not move.is_empty() and move.kind == "kick"
	_attacking = not move.is_empty()
	wrist.plan.at(attack_time, move, _height)
	_step = OffHand.LET_GO if _time < 0.0 or time < _time - 1.0 else clampf(time - _time, 0.0, OffHand.LET_GO)
	_time = time
	arms.mind(action, action_time, move, _step)
	arms.planned = SwordPlan.at(wrist.plan.attack, attack_time, move, wrist.plan.arms)
	lying = Lying.amount(action, action_time)
	_give = 0.0
	if _attacking:
		# Nothing before the first live tick is reached, and none until past the last.
		var before: float = float(move.start) - 1.0 - attack_time
		var after: float = attack_time - float(move.start) - float(move.live)
		var left: float = float(move.total) - attack_time
		_give = clampf(maxf(before, minf(after, left)) / RAMP, 0.0, 1.0)


## joints is what the stand-in's joints() gives; floor_at is the floor's height in
## its space. In a kick the sword hand does not have to follow.
func apply(joints: Dictionary, floor_at: float) -> void:
	Lying.ease_in(joints, lying)
	lunge.into(joints)
	var kicking: bool = _kicking
	var sword: Transform3D = joints.sword
	var along: Vector3 = sword.basis.x.normalized()
	var target: Vector3 = sword.origin + along * float(joints.tip)
	var palm: Vector3 = sword.origin
	if not kicking:
		palm += along * lunge.hand_out(sword.origin, along, float(joints.tip) - LENGTH)
		target = palm + along * LENGTH
	_turn_edge(along, -sword.basis.y.normalized(), target)
	var more := Basis.IDENTITY
	var shift := Vector3.ZERO
	_trunk(joints, more, shift)
	if not kicking:
		var socket: Vector3 = Rig.QUARTER.inverse() * (rig.rest("WeaponR") - rig.rest("RightHand"))
		var wrist: Vector3 = palm - _hand(along) * socket
		more = Reach.lean(rig, wrist, arms.gentle, true).slerp(Basis.IDENTITY, arms.firm)
		_trunk(joints, more, shift)
		shift = _within_legs(joints, Reach.shift(rig, wrist), floor_at)
		_trunk(joints, more, shift)
	var sink: float = _sunk(floor_at)
	if sink > 0.0:
		shift.y += sink
		_trunk(joints, more, shift)
	for i: int in 2:
		_leg(i, joints, floor_at)
	_arms(joints, palm, target, floor_at, kicking, more)


# The weapon's point is down its own -z and its edge toward +y.
func _weapon(along: Vector3) -> Basis:
	var side: Vector3 = (edge - along * edge.dot(along)).normalized()
	return Basis(side.cross(-along), side, -along)


func _hand(along: Vector3) -> Basis:
	return _weapon(along) * held.inverse()


func _trunk(joints: Dictionary, more: Basis, shift: Vector3) -> void:
	var hips: Basis = (joints.hips as Transform3D).basis.orthonormalized()
	var trunk: Basis = more * (joints.trunk as Transform3D).basis.orthonormalized()
	var head: Basis = (joints.head as Transform3D).basis.orthonormalized()
	var legs: Vector3 = (rig.rest("LeftUpperLeg") + rig.rest("RightUpperLeg")) * 0.5
	var lift: Vector3 = (joints.body as Transform3D).basis.y.normalized() * _lift
	rig.place("Hips", (joints.hips as Transform3D).origin + lift + shift
			+ hips * (rig.rest("Hips") - legs))
	rig.turn("Hips", hips)
	var from: Quaternion = hips.get_rotation_quaternion()
	var to: Quaternion = trunk.get_rotation_quaternion()
	rig.turn("Spine", Basis(from.slerp(to, 0.34)))
	rig.turn("Chest", Basis(from.slerp(to, 0.67)))
	rig.turn("UpperChest", trunk)
	rig.turn("Neck", Basis(to.slerp(head.get_rotation_quaternion(), 0.5)))
	rig.turn("Head", head)


# As much of the shift as both planted feet allow.
func _within_legs(joints: Dictionary, shift: Vector3, floor_at: float) -> Vector3:
	var share: float = 1.0
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var from: Vector3 = rig.at(side + "UpperLeg")
		var to: Vector3 = _ankle(i, joints, floor_at)
		var leg: float = rig.rest(side + "UpperLeg").distance_to(rig.rest(side + "LowerLeg")) \
				+ rig.rest(side + "LowerLeg").distance_to(rig.rest(side + "Foot"))
		while share > 0.01 and (from + shift * share).distance_to(to) > maxf(leg * 0.995,
				from.distance_to(to)):
			share -= 0.1
	shift *= maxf(share, 0.0)
	for i: int in 2:
		shift = Reach.off_knee(rig, "Left" if i == 0 else "Right", _ankle(i, joints, floor_at),
				_knee_way(i, joints), shift, floor_at + KNEE + 0.005)
	return shift


# How far he would go under the floor. A body with more parts adds them.
func _sunk(floor_at: float) -> float:
	return Clear.sunk(rig, floor_at)


func _ankle(i: int, joints: Dictionary, floor_at: float) -> Vector3:
	var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
	var target: Vector3 = (joints.ankles[i] as Vector3) + foot.y * (_sole - STAND_ANKLE)
	target.y = maxf(target.y, floor_at + 0.03 + (_sole - 0.03) * maxf(foot.y.y, 0.0))
	return target


# The stand-in's bend of a leg. A straight one has none: it folds the way the hips face.
func _knee_way(i: int, joints: Dictionary) -> Vector3:
	var line: Vector3 = ((joints.ankles[i] as Vector3) - (joints.legs[i] as Vector3)).normalized()
	var knee: Vector3 = (joints.knees[i] as Vector3) - (joints.legs[i] as Vector3)
	return knee - line * knee.dot(line) + (joints.hips as Transform3D).basis.x.normalized() * 0.02


func _leg(i: int, joints: Dictionary, floor_at: float) -> void:
	var side: String = "Left" if i == 0 else "Right"
	var foot: Basis = (joints.feet[i] as Basis).orthonormalized()
	var ankle: Vector3 = _ankle(i, joints, floor_at)
	var pole: Vector3 = Reach.leg(rig, side, ankle, _knee_way(i, joints), floor_at + KNEE,
			joints.has("kneels"))
	Reach.foot(rig, side, foot, floor_at + KNEE, i, joints.get("heel", Vector3.ZERO),
			ankle if joints.has("on_ball") else Vector3.INF, pole)


func _arms(joints: Dictionary, palm: Vector3, target: Vector3, floor_at: float, kicking: bool,
		more: Basis) -> void:
	var sword: Transform3D = joints.sword
	var along: Vector3 = sword.basis.x.normalized()
	var trunk: Basis = more * (joints.trunk as Transform3D).basis.orthonormalized()
	grip = arms.place(1, palm, _hand(along), trunk)
	# From where the hand got to, the sword points at where it should reach.
	var way: Vector3 = along if kicking else (target - grip).normalized()
	way = Clear.above_floor(grip, way, floor_at + POINT_FLOOR, LENGTH)
	var asked: Vector3 = edge
	arms.cutting = _attacking and not kicking
	wrist.aim(arms)
	if kicking:
		way = Clear.of_legs(rig, grip, way, LENGTH)
	else:
		wrist.aid(rig, palm, way, _hand(way), rig.turned("UpperChest"), _step,
				_give if _attacking else 1.0, _attacking, floor_at)
		palm += wrist.pull
		way = wrist.leaning() * way
		edge = wrist.leaning() * edge
	var other: Basis = _weapon(way) * MIRROR * held.inverse() * MIRROR
	arms.room = minf(_give * 2.5, 1.0) if _attacking else 1.0
	grip = off_hand.pose(arms, joints, palm, way, _hand(way), other, GRIP, trunk,
			_kicking or LOOSE.has(_state) or lunge.one_handed and lunge.regrip <= 0.0, not _attacking,
			lying, floor_at, _step, LENGTH, lunge.regrip)
	way = arms.aimed
	grip = wrist.pose(arms, grip, way, _hand(way), rig.turned("UpperChest"), _step, floor_at)
	for attempt: int in 3 if kicking else 0:
		var eased: Basis = wrist.ease_sword(rig)
		way = Clear.of_legs(rig, grip, Clear.above_floor(grip, eased * way, floor_at + POINT_FLOOR, LENGTH), LENGTH)
		edge = eased * edge
		grip = arms.place(1, grip, Basis(way, deg_to_rad(wrist.roll)) * _hand(way),
				rig.turned("UpperChest"), deg_to_rad(wrist.swing))
	blade_edge = edge.rotated(way, deg_to_rad(wrist.roll))
	edge = asked
	point = grip + way * LENGTH
	missing = 0.0 if kicking else point.distance_to(target)
	var head: Basis = (joints.head as Transform3D).basis.orthonormalized()
	rig.turn("Neck", Basis(rig.turned("UpperChest").get_rotation_quaternion().slerp(
			head.get_rotation_quaternion(), 0.5)))
	rig.turn("Head", head)
	arms.close("Right", 1.0)
	arms.close("Left", 1.0 - (0.65 + 0.35 * float(joints.get("open", 0.0))) * off_hand.loose())


# The edge leads the point's travel, and faces down when it rests.
func _turn_edge(along: Vector3, resting: Vector3, tip: Vector3) -> void:
	var wanted: Vector3 = resting
	if _last_tip != Vector3.INF:
		var travel: Vector3 = tip - _last_tip
		travel -= along * travel.dot(along)
		if travel.length() > 0.03:
			wanted = travel.normalized()
	_last_tip = tip
	var next: Vector3 = edge.lerp(wanted, 0.5)
	if next.length() < 0.2:
		next = wanted
	next -= along * next.dot(along)
	if next.length() < 0.001:
		next = resting - along * resting.dot(along)
	next = (next - along * next.dot(along)).normalized()
	var was: Vector3 = edge - along * edge.dot(along)
	if _last_tip != Vector3.INF and was.length() > 0.2:
		var turn: float = was.normalized().signed_angle_to(next, along)
		next = was.normalized().rotated(along, clampf(turn, -EDGE_TURN, EDGE_TURN))
	edge = next


## Forgets the last point, so that a new round turns no edge after it.
func reset() -> void:
	_last_tip = Vector3.INF
	_time = -1.0
	wrist.reset()
	arms.reset()
	lunge.reset()
	edge = Vector3.DOWN
