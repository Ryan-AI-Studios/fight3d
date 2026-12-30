# A fighter at rest on the floor, heavy: flat on its back, or on its side after it
# toppled. Laid over the retargeted model, and eased in and out, so that nothing jumps.
# Its numbers come with the art, in meters and degrees; without them the pose stands.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const Crumple := preload("res://view/model/crumple.gd")
const Flight := preload("res://view/model/flight.gd")
const ThrowBody := preload("res://view/model/throw_body.gd")
const Join := preload("res://view/model/join.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")
const GetUp := preload("res://view/model/get_up.gd")
const Roll := preload("res://view/model/roll.gd")
const GetUpHold := preload("res://view/model/get_up_hold.gd")

## Ticks to settle once it lies, and to leave the floor again.
const SETTLE: float = 9.0
const LEAVE: float = 10.0
## A longer gap than this is another moment: nothing is eased from.
const CUT: float = 30.0
const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
const LIMBS: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg",
		"Foot"]

## How far it has settled, 0 to 1, and on which side of itself: "back" or "side".
var weight: float = 0.0
var way: String = "back"
var _numbers: Dictionary
## Struck down on its feet it crumples, where its art asks for that.
var crumple: Crumple
var _join := Join.new()
var _time: float = -1.0
var _bones: Array[String] = []
## The rest it last had: a turn for each bone, and the hips' way down.
var _kept: Array[Quaternion] = []
var _shift := Vector3.ZERO


func _init(numbers: Dictionary) -> void:
	_numbers = numbers
	if numbers.has("crumple"):
		crumple = Crumple.new()
	_bones.assign(TRUNK)
	for side: String in ["Left", "Right"]:
		for part: String in LIMBS:
			_bones.append(side + part)
	_bones.append("Scabbard")


func reset() -> void:
	weight = 0.0
	_time = -1.0
	_kept.clear()
	_join.reset()
	if crumple != null:
		crumple.reset()


## wanted is "back", "side" or "" for a fighter not at rest; time is in ticks.
## retarget has posed the model from joints; its weapon goes with the hand.
func apply(retarget: RefCounted, joints: Dictionary, wanted: String, time: float,
		floor_at: float, fighter: Dictionary = {}, record: Dictionary = {}, into: float = 0.0) -> void:
	var curve: Variant = joints.get("tail")  # A get-up starts in it, as a roll does.
	_lay(retarget, joints, wanted, time, floor_at, fighter, record, into)
	Flight.land(retarget, fighter)
	_join.apply(retarget, String(fighter.get("action", "")),
			float(fighter.get("action_tick", 0)) + into, time, joints, floor_at)
	if retarget.has_method("grow") and fighter.get("action", "") in ["lie", "rise", "roll", "spring"]:
		var staff: Transform3D = HeldWeapon.of(retarget)
		staff.origin += GetUpHold.off_staff(retarget.rig, LieClear._ends(retarget, staff, joints))
		HeldWeapon.carry(retarget, staff)
	if curve != null and fighter.get("action", "") == "rise":
		joints.tail_from = {"shape": curve, "near": float(fighter.action_tick) + into}


func _lay(retarget: RefCounted, joints: Dictionary, wanted: String, time: float,
		floor_at: float, fighter: Dictionary, record: Dictionary, into: float) -> void:
	if crumple != null and wanted != "side" and crumple.apply(retarget, joints, fighter, time, floor_at, self,
			record):
		weight = 0.0
		_time = -1.0
		return
	var tick: float = float(fighter.get("action_tick", 0)) + into
	if ThrowBody.apply(retarget, joints, record, floor_at, self) or Flight.apply(retarget, joints, fighter, tick, floor_at, self, record):
		weight = 0.0
		_time = time
		return
	if GetUp.apply(retarget, joints, fighter, tick, floor_at, self):
		weight = 0.0
		_time = time
		return
	# A roll ends at rest, to be left as a lie is.
	if Roll.apply(retarget, joints, fighter, tick, floor_at, self):
		weight = 1.0
		_time = time
		return
	var cut: bool = _time < 0.0 or time < _time - 1.0 or time > _time + CUT
	var step: float = 0.0 if cut else maxf(time - _time, 0.0)
	_time = time
	if wanted != "":
		way = wanted
	var goal: float = 0.0 if wanted == "" else 1.0
	weight = goal if cut else move_toward(weight, goal, step / (SETTLE if goal > 0.0 else LEAVE))
	if weight <= 0.0:
		return
	var rig: Rig = retarget.rig
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var hips: Vector3 = rig.at("Hips")
	var posed: Array[Quaternion] = read(rig)
	# Leaving, the rest it had is what fades: made anew, it would lie flat under a
	# body that rolls or rises.
	if wanted != "" or _kept.is_empty():
		var head: Vector3 = (joints.trunk as Transform3D).basis.y
		head.y = 0.0
		head = head.normalized() if head.length() > 0.2 else Vector3.LEFT
		rest_on(rig, way, Vector3(hips.x, floor_at, hips.z), head, weapon, retarget.has_method("grow"))
		_kept = read(rig)
		# The hips are the root: theirs is kept as a turn on the pose, to roll with it.
		_kept[0] = (posed[0].inverse() * _kept[0]).normalized()
		_shift = rig.at("Hips") - hips
	var share: float = smoothstep(0.0, 1.0, weight)
	# The hips' own is a turn on the pose, the others' a place to turn to.
	blend(rig, posed, _kept, weight, true)
	rig.place("Hips", hips + _shift * share)
	var between: bool = share < 1.0
	if between and wanted != "side":
		LieClear.limbs(rig, floor_at, wanted == "back")
	var socket: Vector3 = rig.at("WeaponR")
	var carried: Transform3D = Transform3D(rig.turned("RightHand"), socket) * weapon
	if between:
		carried = LieClear.weapon(retarget, carried, socket, joints, floor_at)
	HeldWeapon.carry(retarget, carried)


func read(rig: Rig) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []
	for bone: String in _bones:
		var id: int = rig.id(bone)
		turns.append(Quaternion.IDENTITY if id < 0
				else rig.skeleton.get_bone_pose_rotation(id).normalized())
	return turns


## Where read() keeps this bone.
func index_of(bone: String) -> int:
	return _bones.find(bone)


## Turns every bone this much of the way between two poses that read() gave,
## eased. root_on_top takes the hips' as a turn laid on the first.
func blend(rig: Rig, from: Array[Quaternion], to: Array[Quaternion], part: float,
		root_on_top: bool = false) -> void:
	var share: float = smoothstep(0.0, 1.0, part)
	for i: int in _bones.size():
		var id: int = rig.id(_bones[i])
		if id >= 0:
			rig.skeleton.set_bone_pose_rotation(id, from[i] * Quaternion.IDENTITY.slerp(to[0], share)
					if root_on_top and i == 0 else from[i].slerp(to[i], share))


# Poses the whole model at rest on a side, its hips over this point of the floor
# and its head this way from them.
func rest_on(rig: Rig, side: String, under: Vector3, head: Vector3, weapon: Transform3D,
		staff: bool) -> void:
	if side == "side":
		_side(rig, under, head, weapon, staff)
	else:
		_back(rig, under, head, weapon, staff)
	# The scabbard under it takes the art's own turn for this, as scabbard.gd does.
	var sheath: int = rig.id("Scabbard")
	var yxz: Array = _numbers[side].get("scabbard", [])
	if sheath >= 0 and not yxz.is_empty():
		rig.skeleton.set_bone_pose_rotation(sheath, Quaternion.from_euler(
				Vector3(deg_to_rad(yxz[1]), deg_to_rad(yxz[0]), deg_to_rad(yxz[2]))))


# How the weapon's own axes lie when it runs along, flat on the floor: the
# sword's edge is level, its flat up.
static func laid(along: Vector3, staff: bool) -> Basis:
	var level: Vector3 = Vector3.UP.cross(along).normalized()
	if staff:
		return Basis(level, -along, level.cross(-along))
	return Basis(level.cross(along), level, along)


# Flat on the back, head toward head: one knee up, one leg long, an arm out with
# the back of its hand down, and the weapon hand on the floor by the hip.
func _back(rig: Rig, under: Vector3, head: Vector3, weapon: Transform3D, staff: bool) -> void:
	var n: Dictionary = _numbers.back
	var right: Vector3 = Vector3.UP.cross(head)
	var body := Basis(Vector3.UP, head, right)
	var ground: float = under.y
	_trunk(rig, body, right, under + Vector3.UP * float(n.hips), n)
	# The long leg, its toes fallen outward, and the other foot flat on the floor.
	var heel: float = ground + float(n.heel)
	var long: Vector3 = _along(rig.at("RightUpperLeg"), -head + right * 0.08,
			_length(rig, "RightUpperLeg", "RightLowerLeg", "RightFoot") * 0.997, heel)
	rig.reach("RightUpperLeg", "RightLowerLeg", "RightFoot", long, Vector3.UP, Vector3.RIGHT)
	rig.turn("RightFoot", Basis(head, -0.45) * body)
	var sole: float = ground + rig.rest("LeftFoot").y + float(n.get("sole", 0.0))
	var drawn: Vector3 = _along(rig.at("LeftUpperLeg"), -head - right * 0.1,
			_length(rig, "LeftUpperLeg", "LeftLowerLeg", "LeftFoot") * 0.62, sole)
	rig.reach("LeftUpperLeg", "LeftLowerLeg", "LeftFoot", drawn, Vector3.UP, Vector3.RIGHT)
	rig.turn("LeftFoot", Basis(-head, Vector3.UP, right))
	_free_arm(rig, "Left", (-right * 0.8 - head * 0.6).normalized(),
			(-right * 0.55 - head * 0.8).normalized(), ground + float(n.elbow), ground + float(n.hand))
	var along: Vector3 = (-head + right * 0.12 - Vector3.UP * float(n.dip)).normalized()
	var turned: Basis = laid(along, staff) * weapon.basis.inverse()
	# The forearm goes out from the blade, or the wrist would have to break to hold it.
	_hold(rig, (right * 0.85 - head * 0.5).normalized(), (-right * 0.55 - head * 0.83).normalized(),
			ground + float(n.elbow), ground + float(n.grip), turned, ground + LieClear.WRIST)


# On the right side, which carries it: the lower arm forward on the floor, the
# upper hand before the chest, both knees bent and the upper one further on.
func _side(rig: Rig, under: Vector3, head: Vector3, weapon: Transform3D, staff: bool) -> void:
	var n: Dictionary = _numbers.side
	var front: Vector3 = Vector3.UP.cross(head)
	var body := Basis(front, head, Vector3.DOWN)
	var ground: float = under.y
	_trunk(rig, body, front, under + Vector3.UP * float(n.hips), n)
	for leg: Array in [["Right", 0.55, 0.45, n.knee, n.ankle], ["Left", 1.15, 0.25,
			n.upper_knee, n.upper_ankle]]:
		var side: String = leg[0]
		var thigh: Vector3 = -head * cos(leg[1]) + front * sin(leg[1])
		var shin: Vector3 = -head * cos(leg[2]) - front * sin(leg[2])
		_limb(rig, side + "UpperLeg", side + "LowerLeg", side + "Foot", thigh, shin,
				ground + float(leg[3]), ground + float(leg[4]), Vector3.RIGHT)
		rig.turn(side + "Foot", body)
	var along: Vector3 = (front * 0.55 + head * 0.85 - Vector3.UP * float(n.dip)).normalized()
	var turned: Basis = laid(along, staff) * weapon.basis.inverse()
	_hold(rig, (front * 0.9 - head * 0.45).normalized(), (front * 0.55 + head * 0.83).normalized(),
			ground + float(n.elbow), ground + float(n.grip), turned)
	_free_arm(rig, "Left", (front * 0.7 - head * 0.7).normalized(),
			(front * 0.75 + head * 0.3).normalized(), ground + float(n.upper_elbow),
			ground + float(n.upper_hand))


# Hips at their place, the back bent toward side's floor by the chest's degrees
# and the neck falling further.
func _trunk(rig: Rig, body: Basis, hinge: Vector3, hips: Vector3, n: Dictionary) -> void:
	rig.place("Hips", hips)
	var chest: float = deg_to_rad(float(n.chest))
	var turns: Array[float] = [0.0, chest * 0.35, chest * 0.7, chest, chest + deg_to_rad(float(n.neck)) * 0.6,
			chest + deg_to_rad(float(n.neck))]
	for i: int in TRUNK.size():
		rig.turn(TRUNK[i], Basis(hinge, turns[i]) * body)
	for side: String in ["Left", "Right"]:
		rig.turn(side + "Shoulder", rig.turned("UpperChest"))


static func _length(rig: Rig, upper: String, lower: String, end: String) -> float:
	return rig.rest(upper).distance_to(rig.rest(lower)) + rig.rest(lower).distance_to(rig.rest(end))


# A point this far from from, toward way over the floor, at this height.
static func _along(from: Vector3, way: Vector3, far: float, height: float) -> Vector3:
	var drop: float = clampf(from.y - height, -far, far)
	var flat: Vector3 = Vector3(way.x, 0.0, way.z).normalized() * sqrt(far * far - drop * drop)
	return Vector3(from.x, from.y - drop, from.z) + flat


# A limb of two bones, its middle joint and end each at a height, each part going
# its own way over the floor.
static func _limb(rig: Rig, upper: String, lower: String, end: String, first: Vector3,
		second: Vector3, middle: float, last: float, rest_pole: Vector3) -> void:
	var from: Vector3 = rig.at(upper)
	var joint: Vector3 = _along(from, first, rig.rest(upper).distance_to(rig.rest(lower)), middle)
	var target: Vector3 = _along(joint, second, rig.rest(lower).distance_to(rig.rest(end)), last)
	rig.reach(upper, lower, end, target, joint - from, rest_pole)


# An arm lying on the floor, its hand palm up.
static func _free_arm(rig: Rig, side: String, first: Vector3, second: Vector3, elbow: float,
		wrist: float) -> void:
	rig.turn(side + "UpperArm", rig.turned(side + "Shoulder"))
	_limb(rig, side + "UpperArm", side + "LowerArm", side + "Hand", first, second, elbow, wrist,
			Vector3.LEFT)
	var fingers: Vector3 = (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand")).normalized()
	# At rest, arms out, the palms face down.
	var at_rest := frame(fingers, Vector3.DOWN)
	var out: Vector3 = Vector3(second.x, 0.0, second.z).normalized()
	rig.turn(side + "Hand", frame(out, Vector3.UP) * at_rest.inverse())


# The weapon hand, turned as the laid weapon asks, its socket at a height.
static func _hold(rig: Rig, first: Vector3, second: Vector3, elbow: float, grip: float,
		turned: Basis, least: float = -INF) -> void:
	rig.turn("RightUpperArm", rig.turned("RightShoulder"))
	var offset: Vector3 = turned * (rig.rest("WeaponR") - rig.rest("RightHand"))
	_limb(rig, "RightUpperArm", "RightLowerArm", "RightHand", first, second, elbow, maxf(grip - offset.y, least),
			Vector3.LEFT)
	rig.turn("RightHand", turned)


static func frame(along: Vector3, facing: Vector3) -> Basis:
	var z: Vector3 = (facing - along * facing.dot(along)).normalized()
	return Basis(along, z.cross(along), z)
