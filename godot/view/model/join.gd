# Some changes of action put a fighter somewhere else in one tick: the blow that
# takes the match leaves him dazed, whatever he was doing, and getting up goes
# from one pose to the next. The pose he was last drawn in is kept, and the new
# one is reached from it over a few ticks, a foot at a time where he gets up.
# Only the picture: a view with no pose before this one draws the new pose at once.
extends RefCounted

const LieRest := preload("res://view/model/lie_rest.gd")

## The ticks each of these is reached over, and after what: "" is after anything.
const OVER: Dictionary = {"dazed": 12.0, "rise": 6.0, "idle": 8.0}
const AFTER: Dictionary = {"dazed": [""], "rise": ["lie", "roll"], "idle": ["rise"]}
## How high a foot is lifted to its new place, in meters, when it has this far to go.
const STEP: float = 0.07
const STRIDE: float = 0.25
## A longer gap than this is another moment: nothing is kept from before it.
const CUT: float = 30.0
## The second hand holds the weapon when its palm is this near its line.
const ON: float = 0.05

var _action: String = ""
var _time: float = 0.0
# Each bone's place and turn, then the two feet, the weapon as it lies from the
# right hand, and the left palm along the weapon, or null where it is elsewhere.
var _last: Array = []
var _from: Array = []
# The step between the two, measured at the first picture of the new pose.
var _gap: Array = []


func reset() -> void:
	_action = ""
	_last = []
	_from = []
	_gap = []


## After the whole pose is made. ticks is how long he has been doing this.
func apply(retarget: RefCounted, action: String, ticks: float, time: float) -> void:
	if time < _time - 1.0 or time > _time + CUT:
		reset()
	_time = time
	if action != _action:
		var told: bool = OVER.has(action) and (AFTER[action].has("") or AFTER[action].has(_action))
		_from = _last if told else []
		_gap = []
		_action = action
	if not _from.is_empty() and ticks > OVER[action]:
		_from = []
	if not _from.is_empty():
		_close(retarget, smoothstep(0.0, OVER[action] + 1.0, ticks), action != "dazed")
	_keep(retarget)


# Lays what is left of the step from the old pose over the new one. Getting up,
# only the gap between the two is eased away, so the new pose moves as fast as it
# did. Dazed, the pose goes on settling: the gap is taken anew, from the old pose.
func _close(retarget: RefCounted, share: float, stepping: bool) -> void:
	var rig: RefCounted = retarget.rig
	var skeleton: Skeleton3D = rig.skeleton
	var feet: Array = [rig.at("LeftFoot"), rig.at("RightFoot")]
	var hand := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var held: Transform3D = hand.affine_inverse() * LieRest.weapon_of(retarget)
	var second: Variant = _second(retarget)
	if _gap.is_empty() or not stepping:
		_gap = []
		for bone: int in skeleton.get_bone_count():
			var was: Array = _from[bone]
			_gap.append([(was[0] as Vector3) - skeleton.get_bone_pose_position(bone), (was[1] as Quaternion)
					* skeleton.get_bone_pose_rotation(bone).normalized().inverse()])
		_gap.append((_from[-4] as Vector3) - (feet[0] as Vector3))
		_gap.append((_from[-3] as Vector3) - (feet[1] as Vector3))
		_gap.append([(_from[-2] as Transform3D).origin - held.origin, (_from[-2] as Transform3D).basis
				.get_rotation_quaternion() * held.basis.get_rotation_quaternion().inverse()])
	var left: float = 1.0 - share
	for bone: int in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone)
				+ (_gap[bone][0] as Vector3) * left)
		skeleton.set_bone_pose_rotation(bone, Quaternion.IDENTITY.slerp(
				(_gap[bone][1] as Quaternion).normalized(), left)
				* skeleton.get_bone_pose_rotation(bone).normalized())
	# Getting up he steps: one foot, then the other. Dazed he only shifts.
	if stepping:
		_step(rig, "Left", feet[0], _gap[-3], clampf(share * 1.6, 0.0, 1.0))
		_step(rig, "Right", feet[1], _gap[-2], clampf(share * 1.6 - 0.6, 0.0, 1.0))
	var turned := Basis(Quaternion.IDENTITY.slerp((_gap[-1][1] as Quaternion).normalized(), left))
	held = Transform3D(turned * held.basis, held.origin + (_gap[-1][0] as Vector3) * left)
	hand = Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	LieRest.carry(retarget, hand * held)
	# Held in both hands before and after, it does not leave one between.
	if second != null and _from[-1] != null:
		_grip(retarget, (_from[-1] as Vector3).lerp(second, share))


func _keep(retarget: RefCounted) -> void:
	var skeleton: Skeleton3D = retarget.rig.skeleton
	var pose: Array = []
	for bone: int in skeleton.get_bone_count():
		pose.append([skeleton.get_bone_pose_position(bone),
				skeleton.get_bone_pose_rotation(bone).normalized()])
	pose.append(retarget.rig.at("LeftFoot"))
	pose.append(retarget.rig.at("RightFoot"))
	var hand := Transform3D(retarget.rig.turned("RightHand"), retarget.rig.at("WeaponR"))
	pose.append(hand.affine_inverse() * LieRest.weapon_of(retarget))
	pose.append(_second(retarget))
	_last = pose


# The left palm in the weapon's own space, or null if it is not on the weapon.
static func _second(retarget: RefCounted) -> Variant:
	var weapon: Transform3D = LieRest.weapon_of(retarget)
	var along: Vector3 = (weapon.basis.y if retarget.has_method("grow") else weapon.basis.z) \
			.normalized()
	var off: Vector3 = retarget.rig.at("WeaponL") - weapon.origin
	if off.slide(along).length() > ON or off.length() > 0.5:
		return null
	return weapon.affine_inverse() * retarget.rig.at("WeaponL")


# Brings the left palm to this place on the weapon, its elbow going as it went.
static func _grip(retarget: RefCounted, place: Vector3) -> void:
	var rig: RefCounted = retarget.rig
	var hand: Basis = rig.turned("LeftHand")
	var elbow: Vector3 = rig.at("LeftLowerArm") - rig.at("LeftUpperArm")
	var short: Vector3 = LieRest.weapon_of(retarget) * place - rig.at("WeaponL")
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
