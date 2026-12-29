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

var _action: String = ""
var _time: float = 0.0
# Each bone's place and turn, then the weapon as it lies from the right hand.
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
		for bone: int in skeleton.get_bone_count():
			var was: Array = _from[bone]
			skeleton.set_bone_pose_position(bone,
					(was[0] as Vector3).lerp(skeleton.get_bone_pose_position(bone), share))
			skeleton.set_bone_pose_rotation(bone,
					(was[1] as Quaternion).slerp(skeleton.get_bone_pose_rotation(bone).normalized(),
					share))
		hand = Transform3D(retarget.rig.turned("RightHand"), retarget.rig.at("WeaponR"))
		LieRest.carry(retarget, hand * (_from[-1] as Transform3D).interpolate_with(held, share))
	_keep(retarget)


func _keep(retarget: RefCounted) -> void:
	var skeleton: Skeleton3D = retarget.rig.skeleton
	var pose: Array = []
	for bone: int in skeleton.get_bone_count():
		pose.append([skeleton.get_bone_pose_position(bone),
				skeleton.get_bone_pose_rotation(bone).normalized()])
	var hand := Transform3D(retarget.rig.turned("RightHand"), retarget.rig.at("WeaponR"))
	pose.append(hand.affine_inverse() * LieRest.weapon_of(retarget))
	_last = pose
