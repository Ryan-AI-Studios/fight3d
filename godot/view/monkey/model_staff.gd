# The finished staff fighter's pose, from his stand-in's. The staff lies exactly
# where the stand-in has it, each palm on it where the stand-in's is, and his
# elbows and knees go the stand-in's way. Where his shorter legs cannot reach the
# floor, the hips come down to them.
extends "res://view/monkey/model_hands.gd"

const MonkeyStaff := preload("res://view/monkey/monkey_staff.gd")

## The most the hips come down for a leg, and the least height a leg is taken to
## have, as a share of its length, for a foot far out to the side.
const DROP_MOST: float = 0.15
const SPLAY: float = 0.5
## A foot this far off the floor asks nothing of the hips.
const AIRBORNE: float = 0.15
## The most the hips' drop changes in a tick: a stride lifts and plants a foot
## faster than a body bobs.
const DROP_TICK: float = 0.03
## How much of the trunk's lean the two lower bones of the back have.
const LOW_BACK: float = 0.9
const MID_BACK: float = 1.0
## Turning over, these stay above the floor too, by about their own thickness.
const LOW_PARTS: Dictionary = {"Tail1": 0.045, "SashFront1": 0.03, "LeftSashBack1": 0.03,
		"RightSashBack1": 0.03}
const TOES: Array[String] = ["LeftToes", "RightToes", "LeftToeTips", "RightToeTips"]
## A back rounded into a ball: how far the neck has come forward at most, in
## radians, shared down the spine.
const CURL: float = 1.8
const FLOOR: Array[String] = ["lie", "roll", "rise", "spring"]
## Which way the staff's side faces as he comes to lie: the drawings on the floor
## are posed round it.
const LAIN_SIDE := Vector3(0.05, 0.96, 0.29)
const SPINE: Array = [["Spine", 0.25], ["Chest", 0.55], ["UpperChest", 0.85], ["Neck", 1.0],
		["Head", 1.1]]

## True on the first ticks of a light blow.
var caught: bool = false
var _side := Vector3.ZERO
var _dropped: float = 0.0


func _init(found: Rig, stand_height: float, hold: Basis, fingers: Dictionary,
		hold_left: Basis) -> void:
	super(found, stand_height, hold, fingers)
	_held_left = hold_left
	_lift = 0.0
	arms.rear_curl = 1.0


func state(action: String, _action_time: float, move: Dictionary, time: float,
		attack_time: float = 0.0, _chest: Vector3 = Vector3.INF) -> void:
	# A new round or a long gap starts the hands afresh.
	if _time < 0.0 or time < _time - 1.0 or time - _time >= 6.0:
		_gripped = false
	_passed = clampf(time - _time, 0.0, 6.0)
	# The staff's roll is carried from tick to tick, and the hands take theirs from
	# the last: coming to lie, both start afresh, or what was drawn before would
	# stay in them all the way up.
	if action in FLOOR and _state not in FLOOR:
		_side = LAIN_SIDE
		_gripped = false
	_state = action
	_time = time
	arm_plan.at(wrist.plan.attack, attack_time, move, _height)


func reset() -> void:
	super()
	_gripped = false
	_side = Vector3.ZERO


func apply(joints: Dictionary, floor_at: float) -> void:
	# A heavy blow's bend, and the steps of a chase or a stagger.
	lunge.reel.into(joints)
	var plain: Dictionary = joints.duplicate() if lunge.struck.on() else {}
	lunge.struck.into(joints)
	lunge.chase.into(joints)
	var shift := Vector3.ZERO
	_body(joints, shift)
	var drop: float = _drop(joints, floor_at)
	# As _planned in the hands: a free hand or a body laid down follows no plan.
	if arm_plan.holds() and float(joints.get("free", 0.0)) <= 0.0 and not resting:
		_dropped = arm_plan.drop()
	else:
		_dropped = drop if not _gripped else move_toward(_dropped, drop, DROP_TICK * _passed)
	shift.y -= _dropped
	_body(joints, shift)
	var sink: float = _sunk(floor_at)
	# His stand-in crouches until its knee is under the floor: he stops at it.
	for knee: Vector3 in joints.knees:
		sink = maxf(sink, floor_at - knee.y)
	if sink > 0.0:
		shift.y += sink
		_body(joints, shift)
	for i: int in 2:
		_leg(i, joints, floor_at)
	# Feet that turn over with him have their toes under their ankles.
	var under: float = 0.0
	for bone: String in TOES:
		if rig.id(bone) >= 0:
			under = maxf(under, floor_at - rig.at(bone).y)
	if under > 0.0:
		shift.y += under
		_body(joints, shift)
		for i: int in 2:
			_leg(i, joints, floor_at)
	if not plain.is_empty():
		_carry(joints, plain, shift, floor_at)
	_staff_from(joints)
	# The blow gives him another grip on the staff, which a hand turning on from
	# the stance's would be ticks in reaching: the fist would close beside it. It
	# takes the new one at once, under cover of the blow.
	if caught:
		_gripped = false
	_hands(joints, floor_at)


func _sunk(floor_at: float) -> float:
	var sink: float = super(floor_at)
	for bone: String in LOW_PARTS:
		if rig.id(bone) >= 0:
			sink = maxf(sink, floor_at + float(LOW_PARTS[bone]) - rig.at(bone).y)
	return sink


# A light blow turns and lowers his stand-in, and his own body, shorter in the
# leg and bent from higher up, does not move quite with it: the staff would end
# up inside him. So it goes by what his chest does from where it would be
# without the blow, and lies against him as it did.
func _carry(joints: Dictionary, plain: Dictionary, shift: Vector3, floor_at: float) -> void:
	var now := Transform3D(rig.turned("UpperChest"), rig.at("UpperChest"))
	_body(plain, Vector3.ZERO)
	var low: float = _drop(plain, floor_at)
	var was := Transform3D(rig.turned("UpperChest"), rig.at("UpperChest") + Vector3.DOWN * low)
	var by: Transform3D = now * was.affine_inverse()
	for key: String in ["staff", "sword"]:
		joints[key] = by * (plain[key] as Transform3D)
	_body(joints, shift)
	for i: int in 2:
		_leg(i, joints, floor_at)


# Hips, spine and head, the spine rounded over its bones when he is a ball.
func _body(joints: Dictionary, shift: Vector3) -> void:
	_trunk(joints, Basis.IDENTITY, shift)
	# He leans much further than a swordsman, from low in the back: spread evenly
	# his head would fall far short of the stand-in's.
	var from: Quaternion = (joints.hips as Transform3D).basis.orthonormalized().get_rotation_quaternion()
	var to: Quaternion = (joints.trunk as Transform3D).basis.orthonormalized().get_rotation_quaternion()
	rig.turn("Spine", Basis(from.slerp(to, LOW_BACK)))
	rig.turn("Chest", Basis(from.slerp(to, MID_BACK)))
	rig.turn("UpperChest", Basis(to))
	var head: Basis = (joints.head as Transform3D).basis.orthonormalized()
	rig.turn("Neck", Basis(to.slerp(head.get_rotation_quaternion(), 0.5)))
	rig.turn("Head", head)
	var tuck: float = joints.get("tuck", 0.0)
	if tuck <= 0.0:
		return
	var across: Vector3 = (joints.trunk as Transform3D).basis.z.normalized()
	var was: Array[Basis] = []
	for bone: Array in SPINE:
		was.append(rig.turned(bone[0]))
	for i: int in SPINE.size():
		rig.turn(SPINE[i][0], Basis(across, -CURL * tuck * float(SPINE[i][1])) * was[i])


# How far the hips come down so that both feet on the floor are reached.
func _drop(joints: Dictionary, floor_at: float) -> float:
	var drop: float = 0.0
	for i: int in 2:
		var side: String = "Left" if i == 0 else "Right"
		var from: Vector3 = rig.at(side + "UpperLeg")
		var to: Vector3 = _ankle(i, joints, floor_at)
		var leg: float = (rig.rest(side + "UpperLeg").distance_to(rig.rest(side + "LowerLeg"))
				+ rig.rest(side + "LowerLeg").distance_to(rig.rest(side + "Foot"))) * 0.995
		var flat: float = Vector2(from.x - to.x, from.z - to.z).length()
		var tall: float = sqrt(maxf(leg * leg - flat * flat, pow(leg * SPLAY, 2.0)))
		var planted: float = clampf(1.0 - (to.y - floor_at - _sole) / AIRBORNE, 0.0, 1.0)
		drop = maxf(drop, (from.y - to.y - tall) * planted)
	return minf(drop, DROP_MOST)


# Long Staff runs out at both ends of the same staff, the wraps and the hands
# where they were. Along the mesh, down is the striking end. The shader's own
# thickening would lengthen it too, so the node is widened instead.
static func grow(mesh: MeshInstance3D, out: float) -> void:
	var paint := mesh.material_override as ShaderMaterial
	paint.set_shader_parameter("grow_down", MonkeyStaff.FRONT * out)
	paint.set_shader_parameter("grow_up", MonkeyStaff.REAR * out)
	mesh.position += mesh.basis.y.normalized() * MonkeyStaff.shift(out)
	var thick: float = 1.0 + MonkeyStaff.THICKER * out
	mesh.scale_object_local(Vector3(thick, 1.0, thick))


# The staff where the stand-in has it, its roll carried on from tick to tick.
func _staff_from(joints: Dictionary) -> void:
	var placed: Transform3D = joints.staff
	var along: Vector3 = placed.basis.x.normalized()
	var side: Vector3 = _side - along * _side.dot(along)
	if side.length() < 0.2:
		side = placed.basis.y - along * placed.basis.y.dot(along)
	_side = side.normalized()
	staff = Transform3D(Basis(_side, -along, _side.cross(-along)), placed.origin)
