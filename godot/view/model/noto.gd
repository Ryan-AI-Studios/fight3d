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
## The way the levelled mouth opens, forward and to his right, so that the far end
## rises behind him; the other hand draws it back this far along that line.
const LEVEL := Vector3(0.5, 0.17, 0.85)
const DRAW: float = 0.1
## How far the trunk turns the right shoulder forward to reach, radians.
const TWIST: float = 0.3
## How far the sword hand reaches from its shoulder.
const REACH: float = 0.6
## How far the second hand's palm is from the mouth, along the scabbard.
const BEHIND: float = 0.055
## How far closed the fingers are round the scabbard, which is thicker than a hilt.
const CURL: float = 0.85
## The most the second hand rolls round the scabbard from palm-to-body, radians.
const ROLL: float = 1.0
## Where each elbow goes, from the chest: beside the body and back for the second
## arm, down and out for the sword arm.
const ELBOW_LEFT := Vector3(-1.0, -0.2, -0.3)
const ELBOW_RIGHT := Vector3(0.0, -0.2, 1.0)
## Ticks of each part, from the tick the sword starts home: the hand takes the
## scabbard, levels it, the point is brought to the mouth; after the click the
## scabbard eases back.
const TAKE := Vector2(-24.0, -10.0)
const TILT := Vector2(-12.0, 2.0)
const BRING := Vector2(-2.0, 14.0)
const BACK := Vector2(4.0, 22.0)


## Whether, at ease, the sword hand lets go of the hilt and hangs, and the ticks
## after the click it takes to.
static var loose: bool = false
const LET_GO := Vector2(8.0, 32.0)


## since is the ticks since the sword started home, and click those it takes. A
## model that is already at ease is given a great since.
static func pose(model: Node3D, since: float, click: float, hands: bool = true) -> void:
	if not hands:
		# Stowed away: only the sword, and no hand on either.
		(model.weapon as MeshInstance3D).transform = along_bend(model.scabbard(), 0.0)
		return
	if since <= TAKE.x:
		return
	var rig: RefCounted = model.retarget.rig
	var take: float = smoothstep(TAKE.x, TAKE.y, since)
	var tilt: float = smoothstep(TILT.x, TILT.y, since) \
			* (1.0 - smoothstep(click + BACK.x, click + BACK.y, since))
	_level(model, rig, tilt)
	var bring: float = smoothstep(BRING.x, BRING.y, since)
	_twist(rig, TWIST * bring * (1.0 - smoothstep(click + BACK.x, click + BACK.y, since)))
	var sheath: Transform3D = model.scabbard()
	_sword(model, rig, sheath, bring, smoothstep(BRING.y, click, since))
	_hand(model, rig, sheath, take)
	if loose:
		_hang(model, rig, smoothstep(click + LET_GO.x, click + LET_GO.y, since))


# Turns the scabbard in the sash and draws it back, this much of the way.
static func _level(model: Node3D, rig: RefCounted, amount: float) -> void:
	if amount <= 0.0:
		return
	var opening: Transform3D = model.scabbard()
	var turn := Quaternion(opening.basis.z, LEVEL.normalized())
	var drawn: Vector3 = LEVEL.normalized() * -DRAW * amount
	var bone: int = rig.id("Scabbard")
	rig.skeleton.set_bone_pose_position(bone, rig.skeleton.get_bone_rest(bone).origin)
	rig.place("Scabbard", rig.at("Scabbard") + drawn)
	rig.turn("Scabbard", Basis(Quaternion.IDENTITY.slerp(turn, amount)) * rig.turned("Scabbard"))


# Turns everything above the hips, the head staying as it looks.
static func _twist(rig: RefCounted, angle: float) -> void:
	if angle <= 0.0:
		return
	var turn := Basis(Vector3.UP, angle)
	rig.turn("Spine", turn * rig.turned("Spine"))
	rig.turn("Neck", turn.inverse() * rig.turned("Neck"))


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
	var from_hand: Transform3D = weapon.transform.orthonormalized()
	var to: Transform3D = along_bend(sheath, out)
	var home: Transform3D = to
	if bring < 1.0:
		# The point goes straight to the mouth, so that it never passes through.
		var palm: Vector3 = from_hand.origin.lerp(to.origin, bring)
		var point: Vector3 = (from_hand.origin - from_hand.basis.z * POINT).lerp(
				to.origin - to.basis.z * POINT * short, bring)
		var back: Vector3 = (palm - point).normalized()
		length = clampf(palm.distance_to(point) / POINT, 0.2, 1.0)
		var edge: Vector3 = _square(from_hand.basis.y.lerp(to.basis.y, bring), back)
		home = Transform3D(Basis(edge.cross(back), edge, back), palm)
	var held: Basis = home.basis
	# A shortened blade is sheared so that its point stays on the scabbard's bend.
	var shear: float = -POINT * (1.0 - length * length) / (2.0 * BEND)
	weapon.transform = Transform3D(Basis(held.x, held.y, held.z * length + held.y * shear),
			home.origin)
	var chest: Basis = rig.turned("UpperChest")
	var arms: RefCounted = model.retarget.arms
	var elbow_was: Vector3 = rig.at("RightLowerArm") - rig.at("RightUpperArm")
	var way: Vector3 = chest * ELBOW_RIGHT
	_wrap(rig, arms, 1, home.origin, held * (model.retarget.held as Basis).inverse(), held.z,
			elbow_was.normalized().slerp(way.normalized(), bring), PI * minf(bring * 6.0, 1.0))


# The sword hand off the hilt, down by his side.
static func _hang(model: Node3D, rig: RefCounted, part: float) -> void:
	if part <= 0.0:
		return
	var arms: RefCounted = model.retarget.arms
	var chest: Basis = rig.turned("UpperChest")
	var gripping: Basis = rig.turned("RightHand")
	var palm: Vector3 = rig.at("WeaponR")
	var elbow: Vector3 = rig.at("RightLowerArm") - rig.at("RightUpperArm")
	var down: Vector3 = rig.at("RightUpperArm") + Vector3(0.03, -0.53, 0.08)
	var way: Vector3 = elbow.normalized().slerp((chest * arms.POLE_RIGHT).normalized(), part)
	arms.place(1, down, Basis.IDENTITY, chest, 0.0, way)
	var hanging: Basis = rig.turned("RightHand")
	if part < 1.0:
		arms.place(1, palm.lerp(down, part), Basis(gripping.get_rotation_quaternion().slerp(
				hanging.get_rotation_quaternion(), part)), chest, 0.0, way)
	arms.close("Right", lerpf(1.0, 0.35, part))


# Places a hand round what it holds, rolled about it as far as the limit toward
# meeting its forearm, and says how the hand then lies.
static func _wrap(rig: RefCounted, arms: RefCounted, i: int, palm: Vector3, hand: Basis,
		rod: Vector3, way: Vector3, limit: float) -> Basis:
	var side: String = "Left" if i == 0 else "Right"
	var fingers: Vector3 = (rig.rest(side + "MiddleProximal") - rig.rest(side + "Hand")).normalized()
	var rolled: Basis = hand
	var roll: float = 0.0
	arms.place(i, palm, rolled, rig.turned("UpperChest"), 0.0, way)
	for step: int in 3:
		var forearm: Vector3 = rig.at(side + "Hand") - rig.at(side + "LowerArm")
		var more: float = _square(rig.turned(side + "Hand") * fingers, rod).signed_angle_to(
				_square(forearm, rod), rod)
		roll = clampf(roll + more, -limit, limit)
		rolled = Basis(rod, roll) * hand
		arms.place(i, palm, rolled, rig.turned("UpperChest"), 0.0, way)
	return rolled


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
	var elbow_was: Vector3 = rig.at("LeftLowerArm") - rig.at("LeftUpperArm")
	# Round the scabbard until the palm faces the body.
	arms.place(0, palm, gripped, chest)
	var toward: Vector3 = rig.at("Spine") - palm
	toward = _square(Vector3(toward.x, 0.0, toward.z), rod)
	var now: Vector3 = _square(rig.turned("LeftHand") * facing, rod)
	gripped = Basis(rod, now.signed_angle_to(toward, rod)) * gripped
	var way: Vector3 = chest * ELBOW_LEFT
	gripped = _wrap(rig, arms, 0, palm, gripped, rod, way, ROLL)
	if amount < 1.0:
		var there: Basis = rig.turned("LeftHand")
		var elbow_way: Vector3 = elbow_was.normalized().slerp(way.normalized(), amount)
		arms.place(0, from.lerp(palm, amount), gripped, chest, 0.0, elbow_way)
		rig.turn("LeftHand", Basis(was.get_rotation_quaternion().slerp(
				there.get_rotation_quaternion(), amount)))
	arms.close("Left", lerpf(1.0, CURL, amount))


static func _square(vector: Vector3, to: Vector3) -> Vector3:
	return (vector - to * vector.dot(to)).normalized()
