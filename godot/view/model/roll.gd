# Rolling along the floor after a knockdown, from the back to the back: he draws
# his knees up, arms and weapon in, turns over as one about his own length and
# opens out to lie again. A pure picture of the tick, so a rewind draws the same.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const Intent := preload("res://sim/intent.gd")

## The staff's arms are long: folded on his chest they would sweep round too fast,
## so his hands go on his thighs.
const LONG_L := Vector3(-0.05, 0.26, -0.12)
const LONG_R := Vector3(-0.495, 0.364, 0.43)
const LONG_ALONG := Vector3(1.088, -0.209, 0.246)
const LONG_LEGS: Dictionary = {"footL": Vector3(0.727, 0.103, -0.063),
		"footR": Vector3(0.858, 0.328, 0.119), "kneeR": Vector3(0.313, 0.194, 0.27)}
## Which way the staff's side faces in his fist all through a roll.
const GRIPPED := Vector3(0.36, -0.31, 0.88)
## A roll's ticks in the rules.
const TICKS: float = 16.0
## The ticks in which he draws in, and at the end opens out.
const IN: float = 8.0
const OUT: float = 8.0
## And the ticks in which his arms do.
const ARMS: float = 4.08
## The staff's arms have further to go: in, and out again.
const STAFF_IN: float = 5.58
const STAFF_OUT: float = 11.0
## How far each of these reaches round its joint, in metres: he is lifted so that
## none goes in the floor as he turns.
const THICK: Dictionary = {"Hips": 0.14, "UpperChest": 0.13, "Head": 0.11,
		"LeftUpperArm": 0.05, "RightUpperArm": 0.05, "LeftLowerArm": 0.06, "RightLowerArm": 0.06,
		"LeftHand": 0.05, "RightHand": 0.05, "LeftLowerLeg": 0.045, "RightLowerLeg": 0.045,
		"LeftFoot": 0.08, "RightFoot": 0.08}
## Of those, what he may rest on: these set his height.
const CARRY: Array[String] = ["Hips", "UpperChest", "Head", "LeftUpperArm", "RightUpperArm"]
## The limbs that get out of the floor's way instead, and how each bends at rest.
const LIMBS: Array = [["LeftUpperArm", "LeftLowerArm", "LeftHand", Vector3.LEFT, "LeftMiddleDistal"],
		["RightUpperArm", "RightLowerArm", "RightHand", Vector3.LEFT, "RightMiddleDistal"],
		["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", Vector3.RIGHT, "LeftToes"],
		["RightUpperLeg", "RightLowerLeg", "RightFoot", Vector3.RIGHT, "RightToes"]]
## How far before him the weapon hand goes to get out from under him.
const REACHED: float = 0.522
## How far his trunk reaches round his spine.
const TRUNK: float = 0.102
## The staff's head is bigger, and furred.
const BIG_HEAD: float = 0.17
## The scabbard as modelled, out and back from the sash, and along the leg.
const SHEATH := Vector3(-0.58, -0.81, -0.3)
const ALONG := Vector3(0.0, -0.99, -0.15)
## The chest is this many ticks ahead of the middle of the turn and the hips as
## many behind it, shared up these bones. The sword only: the staff's long arms
## would be flung round with the chest.
const LEADS: float = 1.0
const TWISTS: Array[String] = ["Spine", "Chest", "UpperChest"]
## How far cloth holds to him as he goes over: none would fly up where he ends.
const HELD: float = 0.92
## Curled up on his back, arms before him, as crumple.gd poses it, places in metres from the hips along the floor. The weapon points toward
## his feet, along what he turns about.
const CURL: Dictionary = {"seat": -90.0, "pitch": 12.0, "roll": 0.0, "yaw": 0.0, "neck": 8.0,
		"toes": 10.0, "footL": Vector3(0.859, 0.136, -0.031), "kneeL": Vector3(0.42, 0.26, -0.11),
		"footR": Vector3(0.67, 0.21, 0.049), "kneeR": Vector3(0.326, 0.111, 0.074),
		"handL": Vector3(-0.2, 0.3, -0.04), "handR": Vector3(-0.037, 0.314, 0.2),
		"staff": Vector3(0.834, 0.194, 0.657)}


## How far round he has come at this tick, 0 to 1. Slow to start, while his
## arms come in, and slow to stop.
static func _turned(tick: float) -> float:
	return clampf(lerpf((tick - 1.0) / (TICKS - 2.0), smoothstep(1.0, TICKS - 1.0, tick), 0.65),
			0.0, 1.0)


# The trunk and shoulders carry him. An arm or leg that would go in the floor
# bends out of its way, elbow or knee up and toward his feet: it never lifts him.
static func _clear(rig: Rig, floor_at: float, much: float, front: Vector3,
		side_at: Vector3, out_by: float) -> void:
	for limb: Array in LIMBS:
		var upper: String = limb[0]
		var lower: String = limb[1]
		var end: String = limb[2]
		var mid: Vector3 = rig.at(lower)
		var to: Vector3 = rig.at(end)
		var under: float = maxf(floor_at + float(THICK[lower]) - mid.y,
				floor_at + float(THICK[end]) - to.y)
		# Toes and fingers reach past the joint: they stay out of it too.
		var tip: String = limb[4]
		var short: float = maxf(0.0, floor_at + 0.03 - rig.at(tip).y) if rig.id(tip) >= 0 else 0.0
		# The sword hand goes out beside him clear of the floor or not: left to the
		# floor's margin it would jump there as it comes into it.
		if under <= -0.04 and short <= 0.0 and (upper != "RightUpperArm" or out_by == 0.0):
			continue
		var share: float = much * clampf((under + 0.04) / 0.1, 0.0, 1.0)
		var turned: Basis = rig.turned(end)
		var bent: Vector3 = (mid - rig.at(upper).lerp(to, 0.5)).normalized()
		to.y += much * (maxf(0.0, floor_at + float(THICK[end]) - to.y) + short)
		if upper == "RightUpperArm":
			# What it holds would go through him: it goes out before his chest.
			# Its own side, turned as he is: front and right together.
			var beside: float = front.z
			var out: float = rig.at("Hips").z + beside * out_by
			to.z = lerpf(to.z, out, much * absf(beside) * signf(out_by))
		rig.reach(upper, lower, end, to, bent.lerp(Vector3(0.6, 0.8, 0.0), share), limb[3])
		rig.turn(end, turned)


# Where what he holds lies in his trunk, it moves out, the hand with it: away
# from the spine, and toward his front where it runs near the middle. It comes on
# with the depth, so nothing jumps.
static func _off_trunk(retarget: RefCounted, joints: Dictionary, front: Vector3,
		floor_at: float) -> void:
	var rig: Rig = retarget.rig
	var weapon: Transform3D = HeldWeapon.of(retarget)
	var ends: Array[Vector3] = LieClear._ends(retarget, weapon, joints)
	var clear: float = TRUNK + (LieClear.STAFF if retarget.has_method("grow") else LieClear.BLADE)
	var push := Vector3.ZERO
	for part: Array in [["Hips", "Chest"], ["Chest", "Neck"]]:
		var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				rig.at(part[0]), rig.at(part[1]), ends[0] + push, ends[1] + push)
		var apart: Vector3 = near[1] - near[0]
		push += (apart + front * 0.05).normalized() * maxf(clear - apart.length(), 0.0)
	# Down only as far as the floor allows.
	push.y = maxf(push.y, minf(floor_at + LieClear.HELD - minf(ends[0].y, ends[1].y), 0.0))
	if push == Vector3.ZERO:
		return
	var turned: Basis = rig.turned("RightHand")
	rig.reach("RightUpperArm", "RightLowerArm", "RightHand", rig.at("RightHand") + push,
			rig.at("RightLowerArm") - rig.at("RightUpperArm"), Vector3.LEFT)
	rig.turn("RightHand", turned)
	weapon.origin += push
	HeldWeapon.carry(retarget, weapon)


## Poses the whole model and its weapon and says so. tick is the action tick with
## the part of one; rest is the LieRest whose helpers it shares.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, tick: float,
		floor_at: float, rest: RefCounted) -> bool:
	if String(fighter.get("action", "")) != "roll":
		return false
	var rig: Rig = retarget.rig
	var staff: bool = retarget.has_method("grow")
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	if staff:
		# How it is turned about its own length is carried from what was drawn
		# before, and his arm is posed round it.
		var along: Vector3 = weapon.basis.y.normalized()
		var side: Vector3 = (GRIPPED - along * GRIPPED.dot(along)).normalized()
		weapon.basis = Basis(side, along, side.cross(along))
	var high: float = rig.rest("Hips").y
	var under := Vector3(rig.at("Hips").x, floor_at, 0.0)
	rest.rest_on(rig, "back", under, Vector3.LEFT, weapon, staff)
	var lain: Array[Quaternion] = rest.read(rig)
	# Some of him rests nearer the floor than he is thick: there it stays so.
	var low: Dictionary = {}
	for bone: String in THICK:
		low[bone] = rig.at(bone).y - floor_at
	var from: Vector3 = rig.at("Hips")
	var spread: Vector3 = rig.at("LeftHand")
	var key: Dictionary = CURL.duplicate()
	key.hips = Vector3(under.x, from.y - floor_at, under.z) / high
	if staff:
		key.handL = LONG_L
		key.handR = LONG_R
		key.staff = LONG_ALONG
		key.merge(LONG_LEGS, true)
	for name: String in ["footL", "footR", "kneeL", "kneeR", "handL", "handR"]:
		key[name] = ((key[name] as Vector3) + Vector3(under.x, 0.0, under.z)) / high
	# On his belly the knees and chin would hold him up: legs long, chin raised.
	var belly: float = smoothstep(0.3, -0.7, cos(TAU * _turned(tick)))
	for short: String in ["L", "R"]:
		key["foot" + short] = (key["foot" + short] as Vector3) + Vector3(0.14 * belly, 0.0, 0.0) / high
		key["knee" + short] = (key["knee" + short] as Vector3).lerp(
				Vector3((key["knee" + short] as Vector3).x, 0.14 / high, key["knee" + short].z), belly)
	key.neck = lerpf(key.neck, -14.0, belly)
	Crumple._pose(rig, key, high, floor_at, weapon, staff, rest, 0.0, LieClear.WRIST, floor_at)
	# His elbows go before him: stuck out to the sides, he would ride over them.
	for side: String in ["Left", "Right"]:
		var hand: Basis = rig.turned(side + "Hand")
		rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", rig.at(side + "Hand"),
				Vector3(1.0, 0.15, -0.3 if side == "Left" else 0.3), Vector3.LEFT)
		rig.turn(side + "Hand", hand)
	# The scabbard lies along the legs, or it would sweep round above him.
	rig.turn("Scabbard", rig.turned("Hips") * Basis(Quaternion(SHEATH.normalized(),
			ALONG.normalized())))
	var curled: Array[Quaternion] = rest.read(rig)
	var at: Vector3 = rig.at("Hips")
	var folded: Vector3 = rig.at("LeftHand")
	# blend() eases it, so it goes evenly here.
	var part: float = clampf(minf(tick / IN, (TICKS - tick) / OUT), 0.0, 1.0)
	# The sword arm is in before he is on it and out only once he is off it. The
	# staff's long arms have too far to go for that and take their time.
	var free: float = clampf(minf(tick / (STAFF_IN if staff else ARMS),
			(TICKS - tick) / (STAFF_OUT if staff else ARMS)), 0.0, 1.0)
	# The staff's own arm waits a tick: drawn in at once it would catch the thigh.
	var arms: float = minf(free, maxf(0.0, (tick - 1.0) / (STAFF_IN - 1.0))) if staff else free
	rest.blend(rig, lain, curled, free)
	var tucked: Array[Quaternion] = rest.read(rig)
	rest.blend(rig, lain, curled, arms)
	var armed: Array[Quaternion] = rest.read(rig)
	rest.blend(rig, lain, curled, part)
	for side: String in ["Left", "Right"]:
		for bone: String in ["Shoulder", "UpperArm", "LowerArm", "Hand"]:
			var id: int = rig.id(side + bone)
			rig.skeleton.set_bone_pose_rotation(id,
					(armed if side == "Right" else tucked)[rest.index_of(side + bone)])
	rig.place("Hips", from.lerp(at, smoothstep(0.0, 1.0, part)))
	# The free hand goes straight in: turned bone by bone it swings up over him.
	rig.reach("LeftUpperArm", "LeftLowerArm", "LeftHand", spread.lerp(folded, smoothstep(0.0, 1.0, free)),
			rig.at("LeftLowerArm") - rig.at("LeftUpperArm"), Vector3.LEFT)
	# Toward the side he goes to, as stand_in.gd turns a roll.
	var up: int = int(int(fighter.move) & Intent.UP != 0) - int(int(fighter.move) & Intent.DOWN != 0)
	var side: float = -1.0 if up * int(fighter.up_side) > 0 else 1.0
	var leads: float = 0.0 if staff else LEADS
	var behind: float = _turned(tick - leads)
	var over := Basis(Vector3.RIGHT, TAU * behind * side)
	var pivot: Vector3 = rig.at("Hips")
	rig.turn("Hips", over * rig.turned("Hips"))
	rig.place("Hips", pivot)
	# The leading shoulder goes down first and the hip follows it round.
	var twist: float = TAU * (_turned(tick + leads) - behind) * side / float(TWISTS.size())
	for bone: String in TWISTS:
		rig.turn(bone, Basis(Vector3.RIGHT, twist) * rig.turned(bone))
	# How far each of those has to come up, the body level.
	var needs: Dictionary = {}
	for bone: String in CARRY:
		var thick: float = BIG_HEAD if staff and bone == "Head" else THICK[bone]
		if staff and bone == "Hips":
			thick = 0.175
		if staff and bone.ends_with("UpperArm"):
			thick = 0.06
		thick = lerpf(minf(thick, low[bone]), thick, part)
		needs[bone] = maxf(0.0, floor_at + thick - rig.at(bone).y)
	# Shoulders and hips are not equally wide: he tips along his length so that
	# both ends of the trunk lie on the floor, and the head need not.
	var shoulders: float = maxf(needs.UpperChest, maxf(needs.LeftUpperArm, needs.RightUpperArm))
	var reach_up: float = pivot.x - rig.at("UpperChest").x
	# The shoulder is down first; the hip follows it two ticks on.
	var tip: float = asin(clampf((shoulders - float(needs.Hips)) / reach_up, -0.35, 0.35)) \
			* smoothstep(1.0, 5.0, tick)
	rig.turn("Hips", Basis(Vector3.BACK, -tip) * rig.turned("Hips"))
	# What tipping could not give the shoulders, the lift does.
	var lift: float = maxf(needs.Hips, shoulders - reach_up * sin(tip))
	rig.place("Hips", pivot + Vector3.UP * lift)
	var head: float = floor_at + (BIG_HEAD if staff else float(THICK.Head)) - rig.at("Head").y
	lift += maxf(0.0, lerpf(0.0, head, part))
	rig.place("Hips", pivot + Vector3.UP * lift)
	_clear(rig, floor_at, clampf(part * (8.0 if staff else 3.0), 0.0, 1.0), over * Vector3.UP, over * Vector3.BACK, 0.0 if staff else REACHED)
	var socket: Vector3 = rig.at("WeaponR")
	var carried: Transform3D = Transform3D(rig.turned("RightHand"), socket) * weapon
	HeldWeapon.carry(retarget, LieClear.weapon(retarget, carried, socket, joints, floor_at))
	_off_trunk(retarget, joints, over * Vector3.UP, floor_at)
	joints.held = HELD * smoothstep(0.0, IN, tick)
	if joints.has("tail"):
		# model_tail.gd draws it on its way from that curve, root first.
		joints.tail_from = {"shape": joints.tail, "near": minf(tick, TICKS - tick)}
	Crumple._wag(rig, joints, part, 1.0)
	return true
