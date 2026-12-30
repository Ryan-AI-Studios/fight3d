# The finished tail: the stand-in's shape over sixteen bones, the last eight a
# little late, and never through the floor, his legs or the staff. For looks only.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Tail := preload("res://view/monkey/tail.gd")
const Life := preload("res://view/monkey/tail_life.gd")
const Turns := preload("res://view/model/cloth_turns.gd")

const BONES: int = 16
## How far the cloth and fur run past the last bone.
const TIP: float = 0.05
## Pieces the stand-in's shape is worked out in, to be measured off bone by bone.
const FINE: int = 48
## From this point on the tail trails behind its pose.
const LAG_FROM: int = 9
## Seconds in which the trailing falls to about a third, and the furthest it trails.
const LAG: float = 0.07
const FURTHEST: float = 0.12
## The radius at the root and at the tip.
const THICK: float = 0.045
const THIN: float = 0.02
## Points this near the root lie between the hips and push away from nothing.
const ROOT_CLEAR: int = 3
const STAFF: float = 0.0225
## A frame counts for no more than this.
const LONGEST: float = 0.05
## The last bones turn no faster than this, in radians a tick: the short end
## would otherwise snap round when the tail above it moves fast. Not on the
## floor, where every way of coming to lie there must be drawn the same.
const SMOOTHED: int = 13
const TURNING: float = 0.14

var rig: Rig
## The points as last drawn, in the fighter's space, for tests.
var points: Array[Vector3] = []
## What it does on its own.
var life := Life.new()

var _length: float = 0.0
## Each bone's length: they are not all alike.
var _bones: Array[float] = []
## Per trailing point, where it was in the world.
var _past: Array[Vector3] = []
## The view's tick, the shape asked for and his place when it was last drawn.
var _drawn_at: float = -INF
var _stood := Transform3D()
var _asked: Array[Vector3] = []


func _init(found: Rig, player: int = 0) -> void:
	rig = found
	life.player = player
	for i: int in range(1, BONES):
		_bones.append(rig.rest("Tail%d" % i).distance_to(rig.rest("Tail%d" % (i + 1))))
	_bones.append(TIP)
	for bone: float in _bones:
		_length += bone


func reset() -> void:
	_past = []
	_drawn_at = -INF
	life.reset()


## Takes note of the fighter, the view's tick, the attack he makes and where he
## is drawn as he is posed, and gives the joints back.
func seen(joints: Dictionary, fighter: Dictionary, clock: float, move: Dictionary,
		body: Transform3D) -> Dictionary:
	life.see(fighter, clock, move, body, joints.hips)
	return joints


# Near either end of a roll the tail is still on its way from, or back to, the
# curve it lies in, hung as stand_in.gd hangs it on its back. The root leaves
# first and the end a tick behind it.
func _leave(shape: Array[Vector3], from: Dictionary, floor_at: float) -> void:
	var lying: Array[Vector3] = Tail.points(rig.at("Tail1"), Basis(Vector3.BACK, PI * 0.5),
			from.shape, _length, FINE, floor_at, THICK)
	# Piece by piece, turning each from the one way to the other: blended point by
	# point, two curves that run different ways fold the tail back on itself.
	var was: Vector3 = shape[0]
	shape[0] = lying[0].lerp(was, smoothstep(0.0, 4.0, float(from.near)))
	for k: int in range(1, shape.size()):
		var share: float = smoothstep(0.0, 4.0, float(from.near) - float(k) / float(shape.size() - 1))
		var lain: Vector3 = lying[k] - lying[k - 1]
		var now: Vector3 = shape[k] - was
		was = shape[k]
		shape[k] = shape[k - 1] + lain.normalized().slerp(now.normalized(), share) \
				* lerpf(lain.length(), now.length(), share)


## joints is the stand-in's, floor_at the floor's height in its space, and delta
## the seconds since the last call.
func settle(joints: Dictionary, delta: float, floor_at: float) -> void:
	var hips: Basis = (joints.hips as Transform3D).basis.orthonormalized()
	var shape: Array[Vector3] = Tail.points(rig.at("Tail1"), hips, joints.tail, _length, FINE,
			floor_at, THICK, joints.get("tail_tip"), life)
	if joints.has("tail_from"):
		_leave(shape, joints.tail_from, floor_at)
	# A point of that shape for the end of every bone.
	var wanted: Array[Vector3] = [shape[0]]
	var along_it: float = 0.0
	for bone: float in _bones:
		along_it += bone
		var part: float = minf(along_it / _length * FINE, FINE - 0.001)
		wanted.append(shape[int(part)].lerp(shape[int(part) + 1], fposmod(part, 1.0)))
	var world: Transform3D = (rig.skeleton.get_parent().get_parent() as Node3D).global_transform \
			if rig.skeleton.is_inside_tree() else Transform3D.IDENTITY
	var ticks: float = clampf(life.clock() - _drawn_at, 0.0, 6.0) if _drawn_at > -INF else -1.0
	_drawn_at = life.clock()
	# Nothing has moved since, as while a blow holds the match: nor does the tail.
	if ticks == 0.0 and _asked == wanted and _stood == world and not points.is_empty():
		_turn(points)
		return
	_asked = wanted
	_stood = world
	var into: Transform3D = world.affine_inverse()
	var fresh: bool = _past.size() != wanted.size() \
			or _past[0].distance_to(world * wanted[0]) > 0.5
	var keep: float = 0.0 if fresh else exp(-minf(delta, LONGEST) / LAG)
	var drawn: Array[Vector3] = [wanted[0]]
	var staff: Transform3D = joints.staff
	var along: Vector3 = staff.basis.x.normalized() * (float(joints.tip) + (joints.grips as Vector2).x)
	# Both legs, hip, knee and foot, asked for once.
	var legs: Array[Vector3] = []
	for part: String in ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
			"RightUpperLeg", "RightLowerLeg", "RightFoot"]:
		legs.append(rig.at(part))
	for k: int in range(1, wanted.size()):
		var at: Vector3 = wanted[k]
		if k >= LAG_FROM and not fresh:
			# Little at first and most at the tip, or the tail would kink where it starts.
			at += (into * _past[k] - at).limit_length(FURTHEST) * keep \
					* (k - LAG_FROM + 1.0) / (BONES - LAG_FROM + 1.0)
		var from: Vector3 = drawn[k - 1]
		var thick: float = lerpf(THICK, THIN, float(k) / BONES)
		at = _reach(from, at, _bones[k - 1])
		if k > ROOT_CLEAR:
			at = _around(from, at, _bones[k - 1], staff.origin - along, staff.origin + along,
					STAFF + thick)
			for hip: int in [0, 3]:
				at = _around(from, at, _bones[k - 1], legs[hip], legs[hip + 1], 0.065 + thick)
				at = _around(from, at, _bones[k - 1], legs[hip + 1], legs[hip + 2], 0.045 + thick)
		if k >= SMOOTHED and ticks >= 0.0 and not fresh and not life.floored:
			at = _turned(from, at, (into * _past[k] - into * _past[k - 1]), ticks * TURNING)
			# Not cleared again: in every move these bones stay well off staff and legs.
		# The floor last, and it wins.
		drawn.append(_above(from, at, _bones[k - 1], floor_at + thick, -hips.x))
	_past = []
	for at: Vector3 in drawn:
		_past.append(world * at)
	points = drawn
	_turn(drawn)


# at, swung round from from no further than this from the way the bone went.
static func _turned(from: Vector3, at: Vector3, was: Vector3, most: float) -> Vector3:
	var now: Vector3 = at - from
	var by: float = was.angle_to(now)
	var round_it: Vector3 = was.cross(now)
	if by <= most or round_it.length_squared() < 1e-12:
		return at
	return from + was.rotated(round_it.normalized(), most).normalized() * now.length()


# The point one bone from from, toward at.
static func _reach(from: Vector3, at: Vector3, bone: float) -> Vector3:
	return from + (at - from).normalized() * bone


# at, one bone from from, kept this far from a line. from may itself lie on that
# distance, where pushing at out and reaching again can end at from or lead in.
static func _around(from: Vector3, at: Vector3, bone: float, start: Vector3, end: Vector3,
		least: float) -> Vector3:
	var pushed: Vector3 = _clear(at, start, end, least)
	if pushed == at:
		return at
	var reached: Vector3 = _reach(from, pushed, bone)
	if pushed.distance_to(from) > 0.0001 and reached.distance_to(
			Geometry3D.get_closest_point_to_segment(reached, start, end)) >= least - 0.001:
		return reached
	var out: Vector3 = from - Geometry3D.get_closest_point_to_segment(from, start, end)
	if out.length() < 0.0001:
		out = pushed - Geometry3D.get_closest_point_to_segment(pushed, start, end)
	out = out.normalized()
	# A step with nothing inward in it cannot end nearer the line than from is.
	var step: Vector3 = pushed - from
	step -= out * minf(step.dot(out), 0.0)
	return from + (step.normalized() if step.length() > 0.0001 else out) * bone


# at brought up to a height, swinging on its bone rather than shortening it.
# behind is the way a bone that hung straight down goes.
static func _above(from: Vector3, at: Vector3, bone: float, height: float,
		behind: Vector3) -> Vector3:
	if at.y >= height:
		return at
	var rise: float = clampf(height - from.y, -bone, bone)
	var flat := Vector2(at.x - from.x, at.z - from.z)
	if flat.length_squared() < 1e-8:
		flat = Vector2(behind.x, behind.z)
	if flat.length_squared() < 1e-8:
		flat = Vector2.DOWN
	flat = flat.normalized() * sqrt(bone * bone - rise * rise)
	return from + Vector3(flat.x, rise, flat.y)


# at pushed out to this far from a line from one point to another.
static func _clear(at: Vector3, from: Vector3, to: Vector3, least: float) -> Vector3:
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(at, from, to)
	var apart: Vector3 = at - near
	if apart.length() >= least:
		return at
	# Right on the line: out to one side of it.
	if apart.length() < 0.0001:
		apart = (to - from).cross(Vector3.UP if absf((to - from).normalized().y) < 0.9 else Vector3.RIGHT)
	return near + apart.normalized() * least


func _turn(drawn: Array[Vector3]) -> void:
	var turned: Basis = rig.turned("Hips")
	var rest := Vector3.ZERO
	for i: int in BONES:
		var bone: String = "Tail%d" % (i + 1)
		if i < BONES - 1:
			rest = (rig.rest("Tail%d" % (i + 2)) - rig.rest(bone)).normalized()
		var from: Vector3 = (turned * rest).normalized()
		# From where the bone really is, so that no lifted root or uneven step
		# adds up along the tail.
		var to: Vector3 = (drawn[i + 1] - rig.at(bone)).normalized()
		turned = Turns.swing(from, to) * turned
		rig.turn(bone, turned)
