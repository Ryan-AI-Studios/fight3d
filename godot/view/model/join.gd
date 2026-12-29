# Some changes of action put a fighter somewhere else in one tick: the blow that
# takes the match leaves him dazed, whatever he was doing. The pose he was last
# drawn in is kept, and the new one is reached from it over a few ticks. Only the
# picture: a view with no pose before this one draws the new pose at once.
extends RefCounted

const LieRest := preload("res://view/model/lie_rest.gd")

## The ticks each of these is reached over.
const OVER: Dictionary = {"dazed": 12.0}
## A longer gap than this is another moment: nothing is kept from before it.
const CUT: float = 30.0
## The second hand holds the weapon when its palm is this near its line.
const ON: float = 0.05

var _action: String = ""
var _time: float = 0.0
# Each bone's place and turn, then the weapon as it lies from the right hand, and
# the left palm along the weapon, or null where that hand is elsewhere.
var _last: Array = []
var _from: Array = []


func reset() -> void:
	_action = ""
	_last = []
	_from = []


## After the whole pose is made. ticks is how long he has been doing this.
func apply(retarget: RefCounted, action: String, ticks: float, time: float) -> void:
	if time < _time - 1.0 or time > _time + CUT:
		reset()
	_time = time
	if action != _action:
		_from = _last if OVER.has(action) else []
		_action = action
	var skeleton: Skeleton3D = retarget.rig.skeleton
	var share: float = 1.0
	if not _from.is_empty():
		share = smoothstep(0.0, OVER[action] + 1.0, ticks)
		if ticks > OVER[action]:
			_from = []
			share = 1.0
	if share < 1.0:
		var hand := Transform3D(retarget.rig.turned("RightHand"), retarget.rig.at("WeaponR"))
		var held: Transform3D = hand.affine_inverse() * LieRest.weapon_of(retarget)
		var second: Variant = _second(retarget)
		for bone: int in skeleton.get_bone_count():
			var was: Array = _from[bone]
			skeleton.set_bone_pose_position(bone,
					(was[0] as Vector3).lerp(skeleton.get_bone_pose_position(bone), share))
			skeleton.set_bone_pose_rotation(bone,
					(was[1] as Quaternion).slerp(skeleton.get_bone_pose_rotation(bone).normalized(),
					share))
		hand = Transform3D(retarget.rig.turned("RightHand"), retarget.rig.at("WeaponR"))
		LieRest.carry(retarget, hand * (_from[-2] as Transform3D).interpolate_with(held, share))
		# Held in both hands before and after, it does not leave one between.
		if second != null and _from[-1] != null:
			_grip(retarget, (_from[-1] as Vector3).lerp(second, share))
	_keep(retarget)


func _keep(retarget: RefCounted) -> void:
	var skeleton: Skeleton3D = retarget.rig.skeleton
	var pose: Array = []
	for bone: int in skeleton.get_bone_count():
		pose.append([skeleton.get_bone_pose_position(bone),
				skeleton.get_bone_pose_rotation(bone).normalized()])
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
