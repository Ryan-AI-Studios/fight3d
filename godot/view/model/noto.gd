# Putting the sword away, over a fighter already posed: the second hand leaves the
# hilt for the scabbard's mouth and levels it, the sword hand brings the point to
# the mouth and slides the blade home along the scabbard's own curve.
extends RefCounted

const SwordElbow := preload("res://view/model/sword_elbow.gd")
const Helpers := preload("res://view/model/helpers.gd")
const Turns := preload("res://view/model/noto_turns.gd")

## In the scabbard's space the palm sits this far before its origin at home, and
## the point, the palm's distance on, enters this far before it.
const HOME: float = 0.093
const POINT: float = 1.10
const MOUTH: float = 0.037
## The blade and the scabbard bend alike: the radius of the bend, in meters.
const BEND: float = 20.0
## The way the levelled mouth opens, forward and to his right, so that the far end
## rises behind him. The scabbard turns about the middle of the sash's loop, which
## sits this far behind its origin, and never leaves it.
const LEVEL := Vector3(0.5, 0.17, 0.85)
const LOOP: float = 0.01
## How far the trunk turns the right shoulder forward to reach, radians.
const TWIST: float = 0.45
## The most a blade changes its length in a tick, and when it starts to shorten.
const SHRINK: float = 0.02
const SHRINK_FROM: float = -5.0
const THUMBS: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
## The second hand's way: how far before the body it swings, in meters, how far
## its elbow goes out on the way (a share of a quarter turn), how far closed it is
## while loose, and the ticks it takes to loosen and to take hold.
const FRONT: float = 0.13
const OUT: float = 0.3
const LOOSE: float = 0.45
const GRASP: float = 6.0
const JOINTS: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand"]
## How far the sword hand reaches from its shoulder.
const REACH: float = 0.66
## How far the second hand's palm is from the mouth, along the scabbard.
const BEHIND: float = 0.055
## How far closed the fingers are round the scabbard, which is thicker than a hilt.
const CURL: float = 0.85
## The most the second hand rolls round the scabbard from palm-to-body, radians.
const ROLL: float = 1.03
## Where the second elbow goes, from the chest: beside the body and back.
const ELBOW_LEFT := Vector3(-0.7, -0.1, -0.1)
const ELBOW_DOWN := Vector3(0.3, -1.0, 0.2)
## Where the sword hand is while the blade is brought round, from the spine.
const AHEAD := Vector3(0.3, -0.18, 0.06)
const SETTLE := Vector2(-6.0, 6.0)
## How far out from its usual place the sword elbow goes, in degrees: all a
## person's does.
const ELBOW_RIGHT: float = 50.0
## When the hilt goes over to the scene's own, before it is brought home.
const HAND_OVER := Vector2(-26.0, -14.0)
## Where the second thumb points its last joint, in the scabbard's space: over the
## top and across, toward the guard.
const THUMB := Vector3(-0.022, 0.03, MOUTH - 0.022)
## Ticks of each part, from the tick the sword starts home: the hand takes the
## scabbard, levels it, the point is brought to the mouth; after the click the
## scabbard eases back.
const TAKE := Vector2(-34.0, 0.0)
const TILT := Vector2(-12.0, 2.0)
const BRING := Vector2(-14.0, 14.0)
const BACK := Vector2(4.0, 22.0)


## At ease the sword hand lets go of the hilt and hangs: the ticks after the click
## it takes to.
const LET_GO := Vector2(8.0, 32.0)


# Before he is posed, with the scene he sheathes in, or {}.
static func carry(arms: RefCounted, scene: Dictionary) -> void:
	var since: float = scene.get("sheathed", -1000.0)
	arms.sheathing = since > -1000.0
	arms.firm = smoothstep(TAKE.x + 12.0, TAKE.x + 20.0, since)


## since counts ticks from the sword starting home, great when at ease, and click
## those it takes.
static func pose(model: Node3D, since: float, click: float, hands: bool = true) -> void:
	if not hands:
		# Stowed away: only the sword, and no hand on either.
		(model.weapon as MeshInstance3D).transform = along_bend(model.scabbard(), 0.0)
		return
	if since <= TAKE.x:
		return
	var rig: RefCounted = model.retarget.rig
	# The strip of coat behind the second arm stays there.
	model.cloth.tucked = true
	var take: float = smoothstep(TAKE.x, TAKE.y, since)
	var tilt: float = smoothstep(TILT.x, TILT.y, since) \
			* (1.0 - smoothstep(click + BACK.x, click + BACK.y, since))
	_level(model, rig, tilt)
	var bring: float = smoothstep(BRING.x, BRING.y, since)
	_twist(rig, TWIST * bring * (1.0 - smoothstep(click + BACK.x, click + BACK.y, since)))
	var sheath: Transform3D = model.scabbard()
	_sword(model, rig, sheath, bring, smoothstep(BRING.y, click, since), since)
	_hand(model, rig, sheath, take, since)
	_hang(model, rig, smoothstep(click + LET_GO.x, click + LET_GO.y, since))
	# The sleeves and wrists follow the arms as they are now.
	Helpers.drive(model.skeleton)


# Turns the scabbard in the sash and draws it back, this much of the way.
static func _level(model: Node3D, rig: RefCounted, amount: float) -> void:
	if amount <= 0.0:
		return
	var bone: int = rig.id("Scabbard")
	# Back where it rests before the mouth is read from it: it may be moved yet.
	rig.skeleton.set_bone_pose_position(bone, rig.skeleton.get_bone_rest(bone).origin)
	var opening: Transform3D = model.scabbard()
	var turn := Quaternion(opening.basis.z, LEVEL.normalized())
	var pivot: Vector3 = opening.origin - opening.basis.z * LOOP
	var round_it := Basis(Quaternion.IDENTITY.slerp(turn, amount))
	rig.place("Scabbard", pivot + round_it * (rig.at("Scabbard") - pivot))
	rig.turn("Scabbard", round_it * rig.turned("Scabbard"))


# Turns everything above the hips, the head staying as it looks.
static func _twist(rig: RefCounted, angle: float) -> void:
	if angle <= 0.0:
		return
	var turn := Basis(Vector3.UP, angle)
	rig.turn("Spine", turn * rig.turned("Spine"))
	rig.turn("Neck", turn.inverse() * rig.turned("Neck"))


# The sword as the model holds it, easing to the scene's own hilt before it is
# brought home: the model's moves out of the trunk in steps.
static func _smoothly(model: Node3D, since: float) -> Transform3D:
	var held: Transform3D = (model.weapon as MeshInstance3D).transform.orthonormalized()
	var sword: Transform3D = model.stand_in_sword()
	var back: Vector3 = -sword.basis.x.normalized()
	var edge: Vector3 = Turns.square(held.basis.y, back)
	var raw := Transform3D(Basis(edge.cross(back), edge, back), sword.origin)
	return held.interpolate_with(raw, smoothstep(HAND_OVER.x, HAND_OVER.y, since))


## Where the sword lies with its palm this far out of home along the bend.
static func along_bend(sheath: Transform3D, out: float) -> Transform3D:
	var centre := Vector3(0.0, -BEND, MOUTH)
	var round_it := Basis(Vector3.RIGHT, out / BEND)
	var home := Vector3(0.0, 0.0, HOME)
	return sheath * Transform3D(round_it, centre + round_it * (home - centre))


static func _sword(model: Node3D, rig: RefCounted, sheath: Transform3D, bring: float,
		slide: float, since: float) -> void:
	var over: float = smoothstep(HAND_OVER.x, HAND_OVER.y, since)
	if over <= 0.0:
		return
	# The furthest out the hand reaches: the point enters from there.
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var full: float = POINT + MOUTH - HOME
	var from: float = full
	if along_bend(sheath, full).origin.distance_to(shoulder) > REACH:
		var near: float = 0.3
		for step: int in 12:
			var middle: float = (near + from) * 0.5
			if along_bend(sheath, middle).origin.distance_to(shoulder) > REACH:
				from = middle
			else:
				near = middle
	# A blade longer than the arm can draw out is shortened to reach the mouth, and
	# is itself again once its point is out of sight.
	var short: float = (HOME + from - MOUTH) / POINT
	var out: float = lerpf(from, 0.0, slide)
	var length: float = maxf(short, 1.0 - SHRINK * maxf(since - SHRINK_FROM, 0.0))
	if slide > 0.0:
		length = lerpf(short, 1.0, minf(slide / 0.92, 1.0))
	var weapon: MeshInstance3D = model.weapon
	var from_hand: Transform3D = _smoothly(model, since)
	var to: Transform3D = along_bend(sheath, out)
	# Across to before the belt on the way, the forearm forward and in: from the
	# spine, which the retargeting's search for room does not turn.
	var chest: Basis = rig.turned("Spine")
	from_hand.origin = from_hand.origin.lerp(rig.at("Spine") + chest * AHEAD, over)
	var home: Transform3D = Turns.swung(from_hand, to, bring)
	var held: Basis = home.basis
	# A shortened blade is sheared so that its point stays on the scabbard's bend.
	var shear: float = -POINT * (1.0 - length * length) / (2.0 * BEND)
	weapon.transform = Transform3D(Basis(held.x, held.y, held.z * length + held.y * shear),
			home.origin)
	var arms: RefCounted = model.retarget.arms
	var elbow_was: Vector3 = rig.at("RightLowerArm") - rig.at("RightUpperArm")
	# Down and out while it is brought round; then as far out as a person's goes.
	var way: Vector3 = (chest * ELBOW_DOWN).normalized().slerp(SwordElbow.pole(shoulder, home.origin,
			chest, 1.0, ELBOW_RIGHT).normalized(), smoothstep(SETTLE.x, SETTLE.y, since))
	_wrap(rig, arms, 1, home.origin, held * (model.retarget.held as Basis).inverse(), held.z,
			elbow_was.normalized().slerp(way.normalized(), over), PI * over)


# The sword hand off the hilt, down by his side.
static func _hang(model: Node3D, rig: RefCounted, part: float) -> void:
	if part <= 0.0:
		return
	var arms: RefCounted = model.retarget.arms
	var chest: Basis = rig.turned("UpperChest")
	var gripping: Array = _joints(rig, "Right")
	var down: Vector3 = rig.at("RightUpperArm") + Vector3(0.03, -0.53, 0.08)
	arms.place(1, down, Basis.IDENTITY, chest, 0.0, chest * arms.POLE_RIGHT)
	_from(rig, "Right", gripping, part)
	arms.close("Right", lerpf(1.0, 0.35, part))


# An arm's four joints as they are turned now.
static func _joints(rig: RefCounted, side: String) -> Array:
	return JOINTS.map(func(joint: String) -> Quaternion:
		return rig.skeleton.get_bone_pose_rotation(rig.id(side + joint)))


# Turns an arm's joints back toward how they were, leaving this part of the change.
static func _from(rig: RefCounted, side: String, was: Array, part: float) -> void:
	for k: int in JOINTS.size():
		var bone: int = rig.id(side + JOINTS[k])
		rig.skeleton.set_bone_pose_rotation(bone,
				(was[k] as Quaternion).slerp(rig.skeleton.get_bone_pose_rotation(bone), part))


# How the thumb's bones turn to lie over the top toward the guard, where a grip
# would fold it under.
static func _thumb(rig: RefCounted, sheath: Transform3D) -> Array:
	for part: String in ["ThumbProximal", "ThumbDistal"]:
		rig.skeleton.set_bone_pose_rotation(rig.id("Left" + part), Quaternion.IDENTITY)
	var root: Vector3 = rig.at("LeftThumbMetacarpal")
	var swing := Quaternion(rig.at("LeftThumbDistal") - root, sheath * THUMB - root)
	rig.turn("LeftThumbMetacarpal", Basis(swing.normalized()) * rig.turned("LeftThumbMetacarpal"))
	return THUMBS.map(func(part: String) -> Quaternion:
		return rig.skeleton.get_bone_pose_rotation(rig.id("Left" + part)))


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
		var more: float = Turns.square(rig.turned(side + "Hand") * fingers, rod).signed_angle_to(
				Turns.square(forearm, rod), rod)
		roll = Turns.within(wrapf(roll + more, -PI, PI), limit)
		rolled = Basis(rod, roll) * hand
		arms.place(i, palm, rolled, rig.turned("UpperChest"), 0.0, way)
	return rolled


# The second hand round the scabbard behind its mouth, the thumb on the mouth's
# side and the palm toward his body; this much of the way there from the hilt.
static func _hand(model: Node3D, rig: RefCounted, sheath: Transform3D, amount: float,
		since: float) -> void:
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
	var was: Quaternion = rig.turned("LeftHand").get_rotation_quaternion()
	var elbow_was: Vector3 = (rig.at("LeftLowerArm") - rig.at("LeftUpperArm")).normalized()
	# Round the scabbard until the palm faces the body.
	arms.place(0, palm, gripped, chest)
	var toward: Vector3 = rig.at("Spine") - palm
	toward = Turns.square(Vector3(toward.x, 0.0, toward.z), rod)
	var now: Vector3 = Turns.square(rig.turned("LeftHand") * facing, rod)
	gripped = Basis(rod, now.signed_angle_to(toward, rod)) * gripped
	var rolled: Basis = _wrap(rig, arms, 0, palm, gripped, rod, chest * ELBOW_LEFT, ROLL)
	# The hand stays loose on its way and takes hold over the last ticks.
	var hold: float = smoothstep(TAKE.y - GRASP, TAKE.y, since)
	var loose: float = lerpf(1.0, LOOSE, smoothstep(TAKE.x, TAKE.x + GRASP, since))
	arms.close("Left", CURL)
	var lain: Array = _thumb(rig, sheath)
	# On the way from the hilt the hand swings out before the sash, its elbow out.
	if amount < 1.0:
		var there: Quaternion = rig.turned("LeftHand").get_rotation_quaternion()
		# Out early and back late, clear of the sash's loop at both ends.
		var along: float = inverse_lerp(TAKE.x, TAKE.y, since)
		var round_it: float = smoothstep(0.0, 0.25, along) * (1.0 - smoothstep(0.75, 1.0, along))
		var way: Vector3 = elbow_was.slerp((chest * ELBOW_LEFT).normalized(), amount)
		way = way.slerp(-chest.z, round_it * OUT)
		arms.place(0, from.lerp(palm, amount) + chest.x * FRONT * round_it, rolled, chest, 0.0, way)
		rig.turn("LeftHand", Basis(was.slerp(there, amount)))
	arms.close("Left", lerpf(loose, CURL, hold))
	for k: int in THUMBS.size():
		var bone: int = rig.id("Left" + THUMBS[k])
		rig.skeleton.set_bone_pose_rotation(bone, rig.skeleton.get_bone_pose_rotation(bone).slerp(
				lain[k], hold))
