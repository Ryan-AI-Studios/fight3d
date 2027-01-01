# What the hilt and chest give an arm that is in the trunk or head, after
# Arms.hold() has placed the hands.
extends RefCounted

const Arms := preload("res://view/model/arms.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const Rig := preload("res://view/model/rig.gd")

## The furthest the chest turns right for a second arm in the trunk, in radians,
## and how much of it each meter inside asks for.
const TURN_OUT: float = 0.6
const TURN_PER_METER: float = 6.0
## Each step places both arms, so there are few: a push goes past what is asked,
## and an arm in by no more than this is left.
const PUSH: float = 1.5
const STEPS: int = 2
const LEFT_IN: float = 0.008
## An answer taken over from the pose before is looked for afresh after so many.
const KEPT_FOR: int = 20


# Standing about, what did it last time is tried before anything is placed, and
# is mostly enough: where the main hand got to, or null.
static func as_before(arms: Arms, best: Array, behind: float, chest: Basis) -> Variant:
	if arms.elbows == null or arms.room < 1.0 or arms.cutting or arms.kept.is_empty() or int(arms.kept[3]) >= KEPT_FOR:
		return null
	var round_to: Basis = Basis(Vector3.UP, arms.kept[1] * (1.0 - arms.firm)) * chest
	arms.rig.turn("UpperChest", round_to)
	var tried: Array = _moved(arms, best, behind, round_to, arms.kept[0])
	# The sword hand falls no further short of its place than it did then.
	if tried[1] <= arms.ON_HILT and arms.sunk_arm() <= arms.kept[2] + 0.005 \
			and (tried[0] as Vector3).distance_to(best[2] + arms.kept[0]) <= arms.kept[4] + 0.005:
		arms.gap = tried[1]
		arms.kept[3] += 1
		return tried[0]
	arms.rig.turn("UpperChest", chest)
	return null


# A second arm that is in the trunk takes the hilt out with it, then turns the
# chest to bring its shoulder round; one just short of the hilt draws it in. The
# hilt stays put on a live tick.
static func out_of_trunk(arms: Arms, best: Array, behind: float, chest: Basis, got: Vector3) -> Vector3:
	if arms.elbows == null:
		return got
	var share: float = 0.0 if arms.planned.is_empty() else float(arms.planned[6])
	if share >= 1.0:
		return _as_planned(arms, best, behind, chest, Vector3.ZERO, 0.0, share)
	var moved := Vector3.ZERO
	var held: Vector3 = got
	var furthest: float = SwordElbow.FURTHEST * arms.room
	if arms.gap > arms.ON_HILT and arms.room > 0.0:
		var near: Vector3 = ((arms.rig.at("LeftUpperArm") - (held - arms.aimed * behind)).normalized() * arms.gap) \
				.limit_length(furthest)
		var tried: Array = _moved(arms, best, behind, chest, near)
		if tried[1] < arms.gap:
			moved = near
			held = tried[0]
			arms.gap = tried[1]
		else:
			_moved(arms, best, behind, chest, moved)
	var deep: float = arms.sunk_arm()
	for again: int in STEPS:
		if deep <= LEFT_IN or arms.room <= 0.0:
			break
		var next: Vector3 = (moved + chest * Vector3.RIGHT * deep * PUSH).limit_length(furthest)
		var tried: Array = _moved(arms, best, behind, chest, next)
		var now: float = arms.sunk_arm()
		if tried[1] > maxf(arms.gap, arms.ON_HILT) or now >= deep:
			# Back to the last that the hand could reach, or that helped.
			_moved(arms, best, behind, chest, moved)
			break
		moved = next
		held = tried[0]
		arms.gap = tried[1]
		deep = now
	var turned: float = 0.0
	var most: float = TURN_OUT * (1.0 - arms.firm)
	var start: Vector3 = held
	for again: int in STEPS:
		if deep <= LEFT_IN or turned <= -most:
			break
		var next: float = maxf(turned - deep * TURN_PER_METER, -most)
		var round_to: Basis = Basis(Vector3.UP, next) * chest
		arms.rig.turn("UpperChest", round_to)
		var tried: Array = _moved(arms, best, behind, round_to, moved)
		var now: float = arms.sunk_arm()
		if tried[1] > maxf(arms.gap, arms.ON_HILT) or (tried[0] as Vector3).distance_to(start) > 0.005 or now >= deep:
			arms.rig.turn("UpperChest", Basis(Vector3.UP, turned) * chest)
			_moved(arms, best, behind, Basis(Vector3.UP, turned) * chest, moved)
			break
		turned = next
		held = tried[0]
		arms.gap = tried[1]
		deep = now
	var local: Vector3 = chest.inverse() * moved
	arms.found = [local.x, local.y, local.z, turned, arms.found[4], arms.found[5]]
	# A cut's answer is no answer for standing.
	arms.kept = [moved, turned, deep, 0, start.distance_to(best[2] + moved)] \
			if arms.room >= 1.0 and not arms.cutting else []
	return held if share <= 0.0 else _as_planned(arms, best, behind, chest, moved, turned, share)


# The hilt out and the chest round as the plan has them, or that share of the way
# from what looking found: none on a live tick, which the hilt's place is kept on.
static func _as_planned(arms: Arms, best: Array, behind: float, chest: Basis, moved: Vector3,
		turned: float, share: float) -> Vector3:
	var p: Array = arms.planned
	var round_to: Basis = Basis(Vector3.UP,
			lerpf(turned, float(p[3]) * arms.room * (1.0 - arms.firm), share)) * chest
	arms.rig.turn("UpperChest", round_to)
	var tried: Array = _moved(arms, best, behind, round_to,
			moved.lerp(chest * Vector3(p[0], p[1], p[2]) * arms.room, share))
	arms.gap = tried[1]
	arms.kept = []
	return tried[0]


# Both hands placed as hold() chose, the hilt moved by: where the main hand got
# to, and how far short the second was left.
static func _moved(arms: Arms, best: Array, behind: float, chest: Basis, by: Vector3) -> Array:
	var got: Vector3 = arms.place(1, best[2] + by, best[4], chest)
	var wanted: Vector3 = got - arms.aimed * behind
	return [got, (arms.place(0, wanted, round_hilt(arms, best[5], arms.aimed, wanted), chest) - wanted).length()]


# The second hand may sit anywhere round the hilt: it takes the side that brings
# its wrist toward its shoulder.
static func round_hilt(arms: Arms, hand: Basis, way: Vector3, palm: Vector3) -> Basis:
	var socket: Vector3 = Rig.QUARTER.inverse() * (arms.rig.rest("WeaponL") - arms.rig.rest("LeftHand"))
	var now: Vector3 = -(hand * socket)
	var wanted: Vector3 = arms.rig.at("LeftUpperArm") - palm
	now -= way * now.dot(way)
	wanted -= way * wanted.dot(way)
	if now.length() < 0.001 or wanted.length() < 0.001:
		return hand
	return Basis(way, clampf(now.signed_angle_to(wanted, way), -Arms.ROUND, Arms.ROUND)) * hand
