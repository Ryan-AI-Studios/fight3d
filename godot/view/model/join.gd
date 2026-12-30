# Some changes of action put a fighter somewhere else in one tick: the blow that
# takes the match leaves him dazed, whatever he was doing, and getting up goes
# from one pose to the next. The pose he was last drawn in is kept, and the new
# one is reached from it over a few ticks, a foot at a time where he gets up.
# Only the picture: a view with no pose before this one draws the new pose at once.
extends RefCounted

const HeldWeapon := preload("res://view/model/held_weapon.gd")
const LieClear := preload("res://view/model/lie_clear.gd")

## The ticks each of these is reached over, and after what: "" is after anything.
const OVER: Dictionary = {"dazed": 12.0, "rise": 6.0, "idle": 8.0}
const AFTER: Dictionary = {"dazed": [""], "rise": ["lie", "roll"],
		"idle": ["rise", "spring"]}
## How high a foot is lifted to its new place, in meters, when it has this far to go.
const STEP: float = 0.07
const STRIDE: float = 0.25
## A longer gap than this is another moment: nothing is kept from before it.
const CUT: float = 30.0
## The second hand holds the weapon when its palm is this near its line.
const ON: float = 0.05
## The right hand holds it when its socket is this near the line.
const HELD: float = 0.1

var _action: String = ""
var _time: float = 0.0
# The pose last drawn: each bone's place and turn, the two feet, the weapon, the
# weapon from the right hand, "held" while it is in that hand, and the left palm
# along the weapon, or null where that hand is elsewhere.
var _last: Dictionary = {}
var _from: Dictionary = {}
# The step between the two, measured at the first picture of the new pose.
var _gap: Dictionary = {}


func reset() -> void:
	_action = ""
	_last = {}
	_from = {}
	_gap = {}


## After the whole pose is made from joints. ticks is how long he has been doing
## this.
func apply(retarget: RefCounted, action: String, ticks: float, time: float, joints: Dictionary,
		floor_at: float) -> void:
	if time < _time - 1.0 or time > _time + CUT:
		reset()
	_time = time
	if action != _action:
		var told: bool = OVER.has(action) and (AFTER[action].has("") or AFTER[action].has(_action))
		_from = _last if told else {}
		_gap = {}
		_action = action
	if not _from.is_empty() and ticks > OVER[action]:
		_from = {}
	if not _from.is_empty():
		var second: Variant = _close(retarget, smoothstep(0.0, OVER[action] + 1.0, ticks),
				action != "dazed")
		# Between two clear poses the weapon can pass under the floor.
		if action != "dazed":
			_clear(retarget, joints, floor_at)
		# Last, or a weapon lifted off the floor would leave the hand behind.
		if second != null:
			grip(retarget, second)
	_keep(retarget)


# Lays what is left of the step from the old pose over the new one. Getting up,
# only the gap between the two is eased away, so the new pose moves as fast as it
# did. Dazed, the pose goes on settling: the gap is taken anew, from the old pose.
# Returns where on the weapon the second hand belongs, or null if not on it.
func _close(retarget: RefCounted, share: float, stepping: bool) -> Variant:
	var rig: RefCounted = retarget.rig
	var skeleton: Skeleton3D = rig.skeleton
	var new: Dictionary = _pose(retarget)
	if _gap.is_empty() or not stepping:
		var bones: Array = []
		for bone: int in skeleton.get_bone_count():
			var was: Array = _from.bones[bone]
			var now: Array = new.bones[bone]
			bones.append([(was[0] as Vector3) - (now[0] as Vector3),
					((was[1] as Quaternion) * (now[1] as Quaternion).inverse()).normalized()])
		# A weapon in the hand before and after goes with the hand. One that lies
		# apart in either goes its own way.
		var kind: String = "from_hand" if _from.held and new.held else "weapon"
		_gap = {"bones": bones, "kind": kind,
				"left": (_from.feet[0] as Vector3) - (new.feet[0] as Vector3),
				"right": (_from.feet[1] as Vector3) - (new.feet[1] as Vector3),
				"origin": (_from[kind] as Transform3D).origin - (new[kind] as Transform3D).origin,
				"turn": ((_from[kind] as Transform3D).basis.get_rotation_quaternion()
						* (new[kind] as Transform3D).basis.get_rotation_quaternion().inverse()).normalized()}
	var left: float = 1.0 - share
	for bone: int in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(bone,
				(new.bones[bone][0] as Vector3) + (_gap.bones[bone][0] as Vector3) * left)
		skeleton.set_bone_pose_rotation(bone, Quaternion.IDENTITY.slerp(_gap.bones[bone][1], left)
				* (new.bones[bone][1] as Quaternion))
	# Getting up he steps: one foot, then the other. Dazed he only shifts.
	if stepping:
		_step(rig, "Left", new.feet[0], _gap.left, clampf(share * 1.6, 0.0, 1.0))
		_step(rig, "Right", new.feet[1], _gap.right, clampf(share * 1.6 - 0.6, 0.0, 1.0))
	var kind: String = _gap.kind
	var weapon: Transform3D = new[kind]
	weapon = Transform3D(Basis(Quaternion.IDENTITY.slerp(_gap.turn, left)) * weapon.basis,
			weapon.origin + (_gap.origin as Vector3) * left)
	if kind == "from_hand":
		# Hand and grip turn back separately and between them would swing it
		# about: it goes straight from where it pointed to where it will.
		if _action == "idle":
			_point(retarget, weapon, (_from.weapon as Transform3D).basis, new.weapon.basis, share)
		weapon = Transform3D(rig.turned("RightHand"), rig.at("WeaponR")) * weapon
	HeldWeapon.carry(retarget, weapon)
	# Held in both hands before and after, it does not leave one between.
	if new.second == null or _from.second == null:
		return null
	return (_from.second as Vector3).lerp(new.second, share)


# Turns the weapon hand until what it holds, carried as in, points this share of
# the way from one to the other.
static func _point(retarget: RefCounted, carried: Transform3D, from: Basis, to: Basis,
		share: float) -> void:
	var rig: RefCounted = retarget.rig
	var axis: int = 1 if retarget.has_method("grow") else 2
	var have: Vector3 = (rig.turned("RightHand") * carried.basis[axis]).normalized()
	var want: Vector3 = from[axis].normalized().slerp(to[axis].normalized(), share)
	rig.turn("RightHand", Basis(Quaternion(have, want)) * rig.turned("RightHand"))


# One in the hand tips about it; one lying apart is lifted as it lies.
func _clear(retarget: RefCounted, joints: Dictionary, floor_at: float) -> void:
	var weapon: Transform3D = HeldWeapon.of(retarget)
	HeldWeapon.carry(retarget, LieClear.weapon(retarget, weapon, retarget.rig.at("WeaponR"), joints,
			floor_at) if _gap.kind == "from_hand"
			else LieClear.above(retarget, weapon, joints, floor_at))


func _keep(retarget: RefCounted) -> void:
	_last = _pose(retarget)


static func _pose(retarget: RefCounted) -> Dictionary:
	var rig: RefCounted = retarget.rig
	var skeleton: Skeleton3D = rig.skeleton
	var bones: Array = []
	for bone: int in skeleton.get_bone_count():
		bones.append([skeleton.get_bone_pose_position(bone),
				skeleton.get_bone_pose_rotation(bone).normalized()])
	var weapon: Transform3D = HeldWeapon.of(retarget)
	var hand := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	return {"bones": bones, "feet": [rig.at("LeftFoot"), rig.at("RightFoot")], "weapon": weapon,
			"from_hand": hand.affine_inverse() * weapon,
			"held": _off_line(retarget, hand.origin) <= HELD, "second": _second(retarget)}


# How far a point is from the weapon's line.
static func _off_line(retarget: RefCounted, point: Vector3) -> float:
	var weapon: Transform3D = HeldWeapon.of(retarget)
	var along: Vector3 = (weapon.basis.y if retarget.has_method("grow") else weapon.basis.z) \
			.normalized()
	return (point - weapon.origin).slide(along).length()


# The left palm in the weapon's own space, or null if it is not on the weapon.
static func _second(retarget: RefCounted) -> Variant:
	var weapon: Transform3D = HeldWeapon.of(retarget)
	var palm: Vector3 = retarget.rig.at("WeaponL")
	if _off_line(retarget, palm) > ON or palm.distance_to(weapon.origin) > 0.5:
		return null
	return weapon.affine_inverse() * palm


# Brings the left palm to this place on the weapon, its elbow going as it went.
static func grip(retarget: RefCounted, place: Vector3) -> void:
	var rig: RefCounted = retarget.rig
	var hand: Basis = rig.turned("LeftHand")
	var elbow: Vector3 = rig.at("LeftLowerArm") - rig.at("LeftUpperArm")
	var short: Vector3 = HeldWeapon.of(retarget) * place - rig.at("WeaponL")
	rig.reach("LeftUpperArm", "LeftLowerArm", "LeftHand", rig.at("LeftHand") + short, elbow,
			Vector3.LEFT)
	rig.turn("LeftHand", hand)


# Sets a foot that still has this much of its gap to go, lifted as it goes, its
# knee bent as the blend has it.
static func _step(rig: RefCounted, side: String, to: Vector3, gap: Vector3, part: float) -> void:
	var sole: Basis = rig.turned(side + "Foot")
	var knee: Vector3 = rig.at(side + "LowerLeg") - rig.at(side + "UpperLeg")
	var lift: float = STEP * sin(PI * part) * minf(gap.length() / STRIDE, 1.0)
	rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot",
			to + gap * (1.0 - smoothstep(0.0, 1.0, part)) + Vector3.UP * lift, knee, Vector3.RIGHT)
	rig.turn(side + "Foot", sole)
