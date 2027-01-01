# Putting the sword away, over a fighter already posed: the second hand leaves the
# hilt for the scabbard's mouth and levels it, the sword hand brings the point to
# the mouth and slides the blade home along the scabbard's own curve.
extends RefCounted

const SwordElbow := preload("res://view/model/sword_elbow.gd")
const Helpers := preload("res://view/model/helpers.gd")
const Turns := preload("res://view/model/noto_turns.gd")
const Hands := preload("res://view/model/noto_hands.gd")
const Rig := preload("res://view/model/rig.gd")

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
const LEVEL := Vector3(0.55, 0.04, 0.84)
const LOOP: float = 0.01
## How far through the loop the scabbard lies as the sword comes, and how much
## further the left hand brings its mouth to meet the guard at the click.
const PUSH: float = -0.008
const CLOSES: float = 0.03
## How far the trunk turns the right shoulder forward to reach, radians.
const TWIST: float = 0.45
## The most a blade changes its length in a tick, and when it starts to shorten.
const SHRINK: float = 0.02
const SHRINK_FROM: float = -8.0
const THUMBS: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
## The second hand's way: how far before the body it swings, in meters, how far
## its elbow goes out on the way (a share of a quarter turn), how far closed it is
## while loose, and the ticks it takes to loosen and to take hold.
const FRONT: float = 0.13
const OUT: float = 0.3
const LOOSE: float = 0.45
const GRASP: float = 6.0
## How far the sword hand reaches from its shoulder.
const REACH: float = 0.66
## How far the second hand's palm is from the mouth, along the scabbard.
const BEHIND: float = 0.068
## How far closed the fingers are round the scabbard, which is thicker than a hilt.
const CURL: float = 0.85
## Where each elbow goes, from the chest: the second's out at his side, and the
## sword's down beside the ribs.
const ELBOW_LEFT := Vector3(-0.15, -0.8, -0.55)
const ELBOW_HOME := Vector3(-0.5, -0.75, 0.35)
const ELBOW_DOWN := Vector3(0.3, -1.0, 0.2)
## Where the sword hand is while the blade is brought round, from the spine.
const AHEAD := Vector3(0.3, -0.18, 0.06)
const SETTLE := Vector2(-6.0, 6.0)
## How far out from its usual place the sword elbow goes, in degrees: all a
## person's does.
const ELBOW_RIGHT: float = 50.0
## When the hilt goes over to the scene's own, before it is brought home.
const HAND_OVER := Vector2(-26.0, -14.0)
## Where the second thumb points its last joint, in the scabbard's space: up over
## the guard's rim, and how far its tip bends down over it.
const THUMB := Vector3(0.0, 0.047, MOUTH - 0.018)
const THUMB_BENT: float = 0.75
## Ticks of each part, from the tick the sword starts home: the hand takes the
## scabbard, levels it, the point is brought to the mouth; after the click the
## scabbard eases back.
const TAKE := Vector2(-34.0, 0.0)
const TILT := Vector2(-6.0, 11.0)
const BRING := Vector2(-14.0, 14.0)
const SHORT_OF: float = 0.07
const BACK := Vector2(26.0, 44.0)


## The last hand's width of the blade goes in slowly and evenly: its length in
## meters, and the ticks it takes, up to the click.
const LAST: float = 0.1
const SLOW: float = 20.0
## Where the second thumb waits for the guard.
const THUMB_WAITS := Vector3(-0.022, 0.03, MOUTH - 0.022)
## The ticks before the click in which the thumb comes on to the guard.
const THUMB_COMES: float = 9.0


# Before he is posed, with the scene he sheathes in, or {}.
static func carry(arms: RefCounted, scene: Dictionary) -> void:
	var since: float = scene.get("sheathed", -1000.0)
	arms.firm = smoothstep(TAKE.x + 12.0, TAKE.x + 20.0, since)
	# A held scene is watched closely until the sheathing takes over.
	arms.gentle = 0.0 if scene.is_empty() else 1.0 - smoothstep(TAKE.x - 16.0, TAKE.x - 1.0, since)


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
	_level(model, rig, tilt, clampf(1.0 - (click - since) / SLOW, 0.0, 1.0))
	var bring: float = smoothstep(BRING.x, BRING.y, since)
	_twist(rig, TWIST * bring * (1.0 - smoothstep(click + BACK.x, click + BACK.y, since)))
	var sheath: Transform3D = model.scabbard()
	_sword(model, rig, sheath, bring, click, since)
	_hand(model, rig, sheath, take, click, since)
	Hands.leave(rig, model.retarget.arms, since - click,
			(model.weapon as MeshInstance3D).transform.basis.z.normalized())
	# The sleeves and wrists follow the arms as they are now.
	Helpers.drive(model.skeleton)


# Turns the scabbard in the sash and draws it back, this much of the way.
static func _level(model: Node3D, rig: RefCounted, amount: float, closed: float) -> void:
	if amount <= 0.0:
		return
	var bone: int = rig.id("Scabbard")
	# Back where it rests before the mouth is read from it: it may be moved yet.
	rig.skeleton.set_bone_pose_position(bone, rig.skeleton.get_bone_rest(bone).origin)
	var opening: Transform3D = model.scabbard()
	var turn := Quaternion(opening.basis.z, LEVEL.normalized())
	var pivot: Vector3 = opening.origin - opening.basis.z * LOOP
	var round_it := Basis(Quaternion.IDENTITY.slerp(turn, amount))
	rig.place("Scabbard", pivot + round_it * (rig.at("Scabbard") - pivot)
			+ LEVEL.normalized() * (PUSH + CLOSES * closed) * amount)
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
		click: float, since: float) -> void:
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
	var out: float = _left(from, click, since)
	var length: float = maxf(short, 1.0 - SHRINK * maxf(since - SHRINK_FROM, 0.0))
	if since > BRING.y:
		length = minf(short + SHRINK * 0.9 * (since - BRING.y), 1.0)
	var weapon: MeshInstance3D = model.weapon
	var from_hand: Transform3D = _smoothly(model, since)
	# Brought up a little short, so that it goes in along the mouth and not across it.
	var to: Transform3D = along_bend(sheath, out + SHORT_OF * (1.0 - smoothstep(0.93, 1.0, bring)))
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
	var toward: Vector3 = elbow_was.normalized().slerp(way.normalized(), over)
	var wrapped: Basis = _wrap(rig, arms, 1, home.origin, held * (model.retarget.held as Basis).inverse(),
			held.z, toward, PI * over)
	var laid: float = smoothstep(BRING.x, BRING.x + 14.0, since)
	if laid > 0.0:
		var chest_up: Basis = rig.turned("UpperChest")
		Hands.lay(rig, arms, 1, home.origin, held.z, Vector3.DOWN, chest_up.x - chest_up.z * 0.5,
				toward.normalized().slerp((chest_up * ELBOW_HOME).normalized(), laid), wrapped, laid)
		Hands.drape(rig, arms, home.origin, held.z, out, laid, since)


# How much blade is still out: quick at first, then slow and even to the click.
static func _left(from: float, click: float, since: float) -> float:
	var slows: float = click - SLOW
	if since >= slows:
		return LAST * clampf((click - since) / SLOW, 0.0, 1.0)
	var span: float = slows - BRING.y
	var t: float = clampf((since - BRING.y) / span, 0.0, 1.0)
	return from * (1.0 + t * t * (2.0 * t - 3.0)) + LAST * t * t * (3.0 - 2.0 * t) \
			- LAST / SLOW * span * t * t * (t - 1.0)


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
		click: float, since: float) -> void:
	var arms: RefCounted = model.retarget.arms
	var chest: Basis = rig.turned("UpperChest")
	var mouth: Vector3 = sheath * Vector3(0.0, 0.0, MOUTH)
	var rod: Vector3 = sheath.basis.z
	var palm: Vector3 = mouth - rod * BEHIND
	var from: Vector3 = rig.at("WeaponL")
	var was: Quaternion = rig.turned("LeftHand").get_rotation_quaternion()
	# The side the elbow stands out to. The upper arm's own way will not do: on an
	# all but straight arm that lies along it, and says nothing.
	var line: Vector3 = (rig.at("LeftHand") - rig.at("LeftUpperArm")).normalized()
	var elbow_was: Vector3 = rig.at("LeftLowerArm") - rig.at("LeftUpperArm")
	elbow_was = (elbow_was - line * elbow_was.dot(line)).normalized()
	# Over the mouth from above and from the left, the forearm round the waist.
	# After the click it goes with the scabbard as that swings back to his hip.
	var swung := Basis(Quaternion(LEVEL.normalized(), rod.normalized())) if since > click \
			else Basis.IDENTITY
	var rolled: Basis = Hands.lay(rig, arms, 0, palm, rod, swung * Vector3(0.0, -1.0, 0.7),
			swung * (chest.x + chest.z), chest * ELBOW_LEFT, Basis.IDENTITY, 1.0)
	# The hand stays loose on its way and takes hold over the last ticks.
	var hold: float = smoothstep(TAKE.y - GRASP, TAKE.y, since)
	var loose: float = lerpf(1.0, LOOSE, smoothstep(TAKE.x, TAKE.x + GRASP, since))
	arms.close("Left", CURL)
	var near: float = smoothstep(click - THUMB_COMES, click, since)
	Hands.thumb(rig, "Left", sheath * THUMB_WAITS.lerp(THUMB, near), THUMB_BENT * near,
			swung * Vector3.DOWN)
	var lain: Array = Hands.turns(rig, "Left", THUMBS)
	# On the way from the hilt the hand swings out before the sash, its elbow out.
	if amount < 1.0:
		var there: Quaternion = rig.turned("LeftHand").get_rotation_quaternion()
		# Out early and back late, clear of the sash's loop at both ends.
		var along: float = inverse_lerp(TAKE.x, TAKE.y, since)
		var round_it: float = smoothstep(0.0, 0.25, along) * (1.0 - smoothstep(0.75, 1.0, along))
		var way: Vector3 = elbow_was.slerp((chest * ELBOW_LEFT).normalized(), amount)
		way = way.slerp(-chest.z, round_it * OUT)
		# The wrist goes by the hand as it is turned now: by how it will be turned
		# at the mouth, it would leap there in the first tick.
		var turned := Basis(was.slerp(there, amount))
		arms.place(0, from.lerp(palm, amount) + chest.x * FRONT * round_it,
				turned * Basis(there).inverse() * rolled, chest, 0.0, way)
		rig.turn("LeftHand", turned)
	arms.close("Left", lerpf(loose, CURL, hold))
	for k: int in THUMBS.size():
		var bone: int = rig.id("Left" + THUMBS[k])
		rig.skeleton.set_bone_pose_rotation(bone, rig.skeleton.get_bone_pose_rotation(bone).slerp(
				lain[k], hold))
