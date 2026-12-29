# Keeps a fighter off the floor on its way down to rest and up again. Turned
# bone by bone, the way between two clear poses can pass under it.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const StaffShape := preload("res://view/monkey/monkey_staff.gd")

## This far above the floor at the least, in meters: elbows and knees, wrists,
## ankles, and the weapon's middle line.
const JOINT: float = 0.07
const WRIST: float = 0.04
const ANKLE: float = 0.05
const HELD: float = 0.025
## The sword's hilt behind the hand that holds it.
const HILT: float = 0.22


# Elbows and knees are lifted only while it settles on its back: rolling out,
# one that points at the floor has two ways round and would flip between them.
# Going onto its side the limbs are left alone altogether, for the same reason.
static func limbs(rig: Rig, floor_at: float, settling: bool) -> void:
	var joint: float = floor_at + JOINT if settling else -INF
	# The weapon hand goes up as far as what it holds would be under.
	var wrist: float = maxf(floor_at + WRIST,
			rig.at("RightHand").y + floor_at + HELD - rig.at("WeaponR").y)
	_bend(rig, ["LeftUpperArm", "LeftLowerArm", "LeftHand"], joint, floor_at + WRIST,
			Vector3.LEFT)
	_bend(rig, ["RightUpperArm", "RightLowerArm", "RightHand"], joint, wrist, Vector3.LEFT)
	for side: String in ["Left", "Right"]:
		_bend(rig, [side + "UpperLeg", side + "LowerLeg", side + "Foot"], joint,
				floor_at + ANKLE, Vector3.RIGHT)


# The weapon tipped about the hand until neither end is under the floor. weapon
# is as retarget would carry it, in the rig's space; hand is where it is held.
static func weapon(retarget: RefCounted, carried: Transform3D, hand: Vector3, joints: Dictionary,
		floor_at: float) -> Transform3D:
	var ends: Array[Vector3] = _ends(retarget, carried, joints)
	var low: Vector3 = ends[0] if ends[0].y < ends[1].y else ends[1]
	var height: float = floor_at + HELD
	if low.y >= height:
		return carried
	var reach: Vector3 = low - hand
	var up: float = clampf(height - hand.y, -reach.length(), reach.length())
	var flat: Vector3 = Vector3(reach.x, 0.0, reach.z).normalized()
	var wanted: Vector3 = flat * sqrt(reach.length_squared() - up * up) + Vector3.UP * up
	if flat == Vector3.ZERO or wanted.is_equal_approx(reach):
		return carried
	var turn := Basis(Quaternion(reach.normalized(), wanted.normalized()))
	return Transform3D(turn * carried.basis, hand + turn * (carried.origin - hand))


# A limb that has dipped is bent back up, its hand or foot turned as it was. The
# elbow or knee goes round only as far as the floor asks, or it would jump.
static func _bend(rig: Rig, limb: Array, middle: float, last: float, rest_pole: Vector3) -> void:
	var from: Vector3 = rig.at(limb[0])
	var joint: Vector3 = rig.at(limb[1])
	var end: Vector3 = rig.at(limb[2])
	if joint.y >= middle and end.y >= last:
		return
	var turned: Basis = rig.turned(limb[2])
	end.y = maxf(end.y, last)
	var upper: float = rig.rest(limb[0]).distance_to(rig.rest(limb[1]))
	var lower: float = rig.rest(limb[1]).distance_to(rig.rest(limb[2]))
	var along: Vector3 = (end - from).normalized()
	var span: float = clampf(from.distance_to(end), absf(upper - lower) + 0.001, upper + lower - 0.0005)
	var near: float = (upper * upper - lower * lower + span * span) / (2.0 * span)
	var radius: float = sqrt(maxf(upper * upper - near * near, 0.0))
	var bend: Vector3 = (joint - from - along * along.dot(joint - from)).normalized()
	var up: Vector3 = Vector3.UP - along * along.y
	var height: float = from.y + along.y * near
	if height + bend.y * radius < middle and radius * up.length() > 0.001:
		var rise: float = clampf((middle - height) / (radius * up.length()), -1.0, 1.0)
		up = up.normalized()
		var aside: Vector3 = (bend - up * up.dot(bend)).normalized()
		bend = up * rise + aside * sqrt(1.0 - rise * rise)
	rig.reach(limb[0], limb[1], limb[2], end, bend, rest_pole)
	rig.turn(limb[2], turned)


# The two ends of the weapon as it would be carried.
static func _ends(retarget: RefCounted, carried: Transform3D, joints: Dictionary) -> Array[Vector3]:
	if retarget.has_method("grow"):
		var half: Vector3 = carried.basis.y * StaffShape.half(joints.get("grown", 0.0))
		return [carried.origin + half, carried.origin - half]
	var long: float = retarget.grip.distance_to(retarget.point)
	return [carried.origin + carried.basis.z * long, carried.origin - carried.basis.z * HILT]
