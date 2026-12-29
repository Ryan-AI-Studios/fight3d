# Putting the sword away, over a fighter already posed: the second hand leaves the
# hilt for the scabbard's mouth and levels it, the sword hand brings the point to
# the mouth and slides the blade home along the scabbard's own curve.
extends RefCounted

## In the scabbard's space the palm sits this far before its origin at home, and
## the point, the palm's distance on, enters this far before it.
const HOME: float = 0.093
const POINT: float = 1.10
const MOUTH: float = 0.037
## The blade and the scabbard bend alike: the radius of the bend, in meters.
const BEND: float = 20.0
## The way the levelled mouth opens, out to his right so that the sword hand stays
## before the belly and in reach, and where the other hand holds it.
const LEVEL := Vector3(0.25, 0.17, 0.95)
const DRAWN := Vector3(0.02, 0.0, 0.0)
## How far the sword hand reaches from its shoulder.
const REACH: float = 0.6
## How far the second hand's palm is from the mouth, along the scabbard.
const BEHIND: float = 0.055
## How far closed the fingers are round the scabbard, which is thicker than a hilt.
const CURL: float = 0.85
## The most the second hand rolls round the scabbard from palm-to-body, radians.
const ROLL: float = 1.0
## Ticks of each part, from the tick the sword starts home: the hand takes the
## scabbard, levels it, the point is brought to the mouth; after the click the
## scabbard eases back.
const TAKE := Vector2(-24.0, -10.0)
const TILT := Vector2(-12.0, 2.0)
const BRING := Vector2(-2.0, 14.0)
const BACK := Vector2(4.0, 22.0)


## since is the ticks since the sword started home, and click those it takes. A
## model that is already at ease is given a great since.
static func pose(model: Node3D, since: float, click: float) -> void:
	if since <= TAKE.x:
		return
	var rig: RefCounted = model.retarget.rig
	var take: float = smoothstep(TAKE.x, TAKE.y, since)
	var tilt: float = smoothstep(TILT.x, TILT.y, since) \
			* (1.0 - smoothstep(click + BACK.x, click + BACK.y, since))
	_level(model, rig, tilt)
	var sheath: Transform3D = model.scabbard()
	_sword(model, rig, sheath, smoothstep(BRING.x, BRING.y, since), smoothstep(BRING.y, click, since))
	_hand(model, rig, sheath, take)


# Turns the scabbard in the sash and draws it back, this much of the way.
static func _level(model: Node3D, rig: RefCounted, amount: float) -> void:
	if amount <= 0.0:
		return
	var opening: Transform3D = model.scabbard()
	var turn := Quaternion(opening.basis.z, LEVEL.normalized())
	var bone: int = rig.id("Scabbard")
	rig.skeleton.set_bone_pose_position(bone, rig.skeleton.get_bone_rest(bone).origin)
	rig.place("Scabbard", rig.at("Scabbard") + DRAWN * amount)
	rig.turn("Scabbard", Basis(Quaternion.IDENTITY.slerp(turn, amount)) * rig.turned("Scabbard"))


## Where the sword lies with its palm this far out of home along the bend.
static func along_bend(sheath: Transform3D, out: float) -> Transform3D:
	var centre := Vector3(0.0, -BEND, MOUTH)
	var round_it := Basis(Vector3.RIGHT, out / BEND)
	var home := Vector3(0.0, 0.0, HOME)
	return sheath * Transform3D(round_it, centre + round_it * (home - centre))


static func _sword(model: Node3D, rig: RefCounted, sheath: Transform3D, bring: float,
		slide: float) -> void:
	if bring <= 0.0:
		return
	# The furthest out the hand reaches: the point enters from there.
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var full: float = POINT + MOUTH - HOME
	var from: float = full
	while from > 0.3 and along_bend(sheath, from).origin.distance_to(shoulder) > REACH:
		from -= 0.02
	# A blade longer than the arm can draw out is shortened to reach the mouth, and
	# is itself again once its point is out of sight.
	var short: float = (HOME + from - MOUTH) / POINT
	var out: float = lerpf(from, 0.0, slide)
	var length: float = lerpf(1.0, short, bring) if slide <= 0.0 \
			else lerpf(short, 1.0, minf(slide * 2.0, 1.0))
	var weapon: MeshInstance3D = model.weapon
	var home: Transform3D = weapon.transform.orthonormalized().interpolate_with(
			along_bend(sheath, out), bring)
	var held: Basis = home.basis.orthonormalized()
	weapon.transform = Transform3D(Basis(held.x, held.y, held.z * length), home.origin)
	var chest: Basis = rig.turned("UpperChest")
	model.retarget.arms.place(1, home.origin, held * (model.retarget.held as Basis).inverse(), chest)


# The second hand round the scabbard behind its mouth, the thumb on the mouth's
# side and the palm toward his body; this much of the way there from the hilt.
static func _hand(model: Node3D, rig: RefCounted, sheath: Transform3D, amount: float) -> void:
	var arms: RefCounted = model.retarget.arms
	var chest: Basis = rig.turned("UpperChest")
	var mouth: Vector3 = sheath * Vector3(0.0, 0.0, MOUTH)
	var rod: Vector3 = sheath.basis.z
	var palm: Vector3 = mouth - rod * BEHIND
	# As a second hand holds a hilt whose point is out of the mouth.
	var mirror := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
	var side: Vector3 = (Vector3.DOWN - rod * Vector3.DOWN.dot(rod)).normalized()
	var gripped: Basis = Basis(side.cross(-rod), side, -rod) * mirror \
			* (model.retarget.held as Basis).inverse() * mirror
	var fingers: Vector3 = (rig.rest("LeftMiddleProximal") - rig.rest("LeftHand")).normalized()
	var thumb: Vector3 = rig.rest("LeftThumbMetacarpal") - rig.rest("LeftHand")
	var facing: Vector3 = fingers.cross(thumb).normalized()
	if facing.dot(rig.rest("WeaponL") - rig.rest("LeftHand")) < 0.0:
		facing = -facing
	var from: Vector3 = rig.at("WeaponL")
	var was: Basis = rig.turned("LeftHand")
	# Round the scabbard until the palm faces the body.
	arms.place(0, palm, gripped, chest)
	var toward := Vector3(-1.0, 0.0, 0.4)
	toward = _square(toward, rod)
	var now: Vector3 = _square(rig.turned("LeftHand") * facing, rod)
	gripped = Basis(rod, now.signed_angle_to(toward, rod)) * gripped
	# The elbow that bends the wrist least, beside the body and back; the hand
	# rolls round the scabbard to meet its forearm, the palm still toward him.
	var best := Vector3.ZERO
	var held: Basis = gripped
	var least: float = INF
	for step: int in 48:
		var angle: float = step % 24 * TAU / 24.0
		var way: Vector3 = chest * Vector3(-0.35 if step < 24 else 0.5, sin(angle), -cos(angle))
		arms.place(0, palm, gripped, chest, 0.0, way)
		var forearm: Vector3 = rig.at("LeftHand") - rig.at("LeftLowerArm")
		var roll: float = clampf(_square(rig.turned("LeftHand") * fingers, rod).signed_angle_to(
				_square(forearm, rod), rod), -ROLL, ROLL)
		var rolled: Basis = Basis(rod, roll) * gripped
		arms.place(0, palm, rolled, chest, 0.0, way)
		var elbow: Vector3 = rig.at("LeftLowerArm")
		var bent: float = (rig.turned("LeftHand") * fingers).angle_to(rig.at("LeftHand") - elbow)
		var cost: float = bent + maxf(elbow.y - rig.at("LeftUpperArm").y + 0.05, 0.0) * 8.0 \
				+ maxf(elbow.x - rig.at("LeftUpperArm").x, 0.0) * 4.0 + arms.sunk_arm() * 20.0
		if cost < least:
			least = cost
			best = way
			held = rolled
	gripped = held
	arms.place(0, palm, gripped, chest, 0.0, best)
	if amount < 1.0:
		var there: Basis = rig.turned("LeftHand")
		var elbow_way: Vector3 = best.lerp(chest * arms.POLE_LEFT, 1.0 - amount)
		arms.place(0, from.lerp(palm, amount), gripped, chest, 0.0, elbow_way)
		rig.turn("LeftHand", Basis(was.get_rotation_quaternion().slerp(
				there.get_rotation_quaternion(), amount)))
	arms.close("Left", lerpf(1.0, CURL, amount))


static func _square(vector: Vector3, to: Vector3) -> Vector3:
	return (vector - to * vector.dot(to)).normalized()
