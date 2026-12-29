# The hands' shapes as the sword goes home: each lies over what it holds from
# above, the sword hand's fingers down the front of the hilt and its thumb under.
extends RefCounted

const Turns := preload("res://view/model/noto_turns.gd")
const Rig := preload("res://view/model/rig.gd")

## Where the sword elbow goes, from the chest: down beside the ribs.
const RIBS := Vector3(-0.5, -0.8, 0.15)
## How much of the way each hand, second then sword, turns from its forearm's line
## to square across the rod.
const ACROSS: Array[float] = [0.5, 0.25]
## How far closed each joint of a finger hangs over the hilt, base to end; the
## little finger's when lifted off last.
const DRAPE: Dictionary = {"Index": [0.5, 1.1, 1.0], "Middle": [0.55, 1.15, 1.0],
		"Ring": [0.55, 1.1, 0.95], "Little": [0.45, 0.8, 0.6]}
const LIFTED: Array[float] = [0.15, 0.3, 0.2]
const JOINTS: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand"]
## After the click both hands rest; then the sword hand lifts straight off the
## hilt, so far in meters, and goes to hang: the ticks after the click.
const LIFT := Vector2(8.0, 18.0)
const LIFTS: float = 0.09
const LET_GO := Vector2(18.0, 40.0)


## The orientation of a hand whose fingers point along fingers, its palm toward palm.
static func facing(rig: RefCounted, side: String, fingers: Vector3, palm: Vector3) -> Basis:
	var hand: Vector3 = rig.rest(side + "Hand")
	var along: Vector3 = (rig.rest(side + "MiddleProximal") - hand).normalized()
	var flat: Vector3 = along.cross(rig.rest(side + "ThumbMetacarpal") - hand).normalized()
	if flat.dot(rig.rest("Weapon" + side.left(1)) - hand) < 0.0:
		flat = -flat
	flat = Turns.square(flat, along)
	var wanted: Vector3 = fingers.normalized()
	var under: Vector3 = Turns.square(palm, wanted)
	return Basis(wanted, under, wanted.cross(under)) * Basis(along, flat, along.cross(flat)).inverse() \
			* Rig.QUARTER


## Lays a hand over a rod at palm, the elbow toward pole, this much of the way
## from the turn it had. under is where its palm looks, fingers where they would
## point were the arm not there. Returns how the hand lies.
static func lay(rig: RefCounted, arms: RefCounted, i: int, palm: Vector3, rod: Vector3,
		under: Vector3, fingers: Vector3, pole: Vector3, was: Basis, amount: float) -> Basis:
	var side: String = "Left" if i == 0 else "Right"
	var chest: Basis = rig.turned("UpperChest")
	var toward: Vector3 = Turns.square(fingers, rod)
	var hand: Basis
	for step: int in 4:
		var lain: Basis = facing(rig, side, toward, under)
		hand = Basis(was.get_rotation_quaternion().slerp(lain.get_rotation_quaternion(), amount))
		arms.place(i, palm, hand, chest, 0.0, pole)
		var forearm: Vector3 = (rig.at(side + "Hand") - rig.at(side + "LowerArm")).normalized()
		toward = forearm.slerp(Turns.square(forearm, rod), ACROSS[i])
	return hand


## Lays a thumb's last joint toward a point, the tip bent down by bend radians.
static func thumb(rig: RefCounted, side: String, point: Vector3, bend: float = 0.0) -> void:
	for part: String in ["ThumbProximal", "ThumbDistal"]:
		rig.skeleton.set_bone_pose_rotation(rig.id(side + part), Quaternion.IDENTITY)
	var root: Vector3 = rig.at(side + "ThumbMetacarpal")
	var swing := Quaternion(rig.at(side + "ThumbDistal") - root, point - root)
	rig.turn(side + "ThumbMetacarpal", Basis(swing.normalized()) * rig.turned(side + "ThumbMetacarpal"))
	var last: Vector3 = rig.at(side + "ThumbDistal") - rig.at(side + "ThumbProximal")
	var axis: Vector3 = last.cross(Vector3.DOWN)
	if bend != 0.0 and axis.length() > 0.001:
		rig.turn(side + "ThumbDistal", Basis(axis.normalized(), bend) * rig.turned(side + "ThumbDistal"))


## The sword hand's fingers over the hilt, out the length of blade left to go: the
## little finger lifts off near home.
static func drape(rig: RefCounted, arms: RefCounted, palm: Vector3, rod: Vector3, out: float,
		amount: float) -> void:
	var gripped: Dictionary = {}
	for bone: String in arms.curl:
		if bone.begins_with("Right"):
			gripped[bone] = rig.skeleton.get_bone_pose_rotation(rig.id(bone))
	var lift: float = 1.0 - smoothstep(0.08, 0.16, out)
	# They hold a little until the hilt is nearly home, then only rest.
	var holds: float = lerpf(1.0, 1.15, smoothstep(0.02, 0.08, out))
	for finger: String in DRAPE:
		for joint: int in 3:
			var bone: String = "Right" + finger + ["Proximal", "Intermediate", "Distal"][joint]
			var closed: float = DRAPE[finger][joint] * holds
			if finger == "Little":
				closed = lerpf(closed, LIFTED[joint], lift)
			rig.skeleton.set_bone_pose_rotation(rig.id(bone),
					Quaternion.IDENTITY.slerp(arms.curl[bone], closed))
	# The first finger lies close by the second.
	var first: Vector3 = rig.at("RightIndexIntermediate") - rig.at("RightIndexProximal")
	var second: Vector3 = rig.at("RightMiddleIntermediate") - rig.at("RightMiddleProximal")
	rig.turn("RightIndexProximal", Basis(Quaternion.IDENTITY.slerp(
			Quaternion(first.normalized(), second.normalized()), 0.6)) * rig.turned("RightIndexProximal"))
	thumb(rig, "Right", palm + Vector3.DOWN * 0.03 - rod * 0.05)
	for bone: String in gripped:
		rig.skeleton.set_bone_pose_rotation(rig.id(bone), (gripped[bone] as Quaternion).slerp(
				rig.skeleton.get_bone_pose_rotation(rig.id(bone)), amount))


## The sword hand's fingers toward closed this far, this much of the way.
static func relax(rig: RefCounted, arms: RefCounted, closed: float, part: float) -> void:
	for bone: String in arms.curl:
		if bone.begins_with("Right"):
			var id: int = rig.id(bone)
			rig.skeleton.set_bone_pose_rotation(id, rig.skeleton.get_bone_pose_rotation(id).slerp(
					Quaternion.IDENTITY.slerp(arms.curl[bone], closed), part))


## Bones of one side as they are turned now.
static func turns(rig: RefCounted, side: String, bones: Array[String]) -> Array:
	return bones.map(func(bone: String) -> Quaternion:
		return rig.skeleton.get_bone_pose_rotation(rig.id(side + bone)))


## The sword hand after the click, this many ticks ago: up off the hilt, its
## fingers open, and down to his side.
static func leave(rig: RefCounted, arms: RefCounted, after: float) -> void:
	var up: float = smoothstep(LIFT.x, LIFT.y, after)
	if up <= 0.0:
		return
	var chest: Basis = rig.turned("UpperChest")
	var palm: Vector3 = rig.at("RightHand") + rig.turned("RightHand") \
			* (rig.rest("WeaponR") - rig.rest("RightHand"))
	arms.place(1, palm + Vector3.UP * LIFTS * up, rig.turned("RightHand") * Rig.QUARTER, chest, 0.0,
			rig.at("RightLowerArm") - rig.at("RightUpperArm"))
	relax(rig, arms, 0.35, up)
	var down: float = smoothstep(LET_GO.x, LET_GO.y, after)
	if down <= 0.0:
		return
	var was: Array = turns(rig, "Right", JOINTS)
	arms.place(1, rig.at("RightUpperArm") + Vector3(0.03, -0.53, 0.08), Basis.IDENTITY, chest, 0.0,
			chest * arms.POLE_RIGHT)
	for k: int in JOINTS.size():
		var bone: int = rig.id("Right" + JOINTS[k])
		rig.skeleton.set_bone_pose_rotation(bone,
				(was[k] as Quaternion).slerp(rig.skeleton.get_bone_pose_rotation(bone), down))
	# Out round the hip on the way: straight down goes through it.
	rig.turn("RightUpperArm", Basis(chest.x.normalized(), -0.3 * sin(PI * down))
			* rig.turned("RightUpperArm"))
