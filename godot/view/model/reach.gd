# Gets the sword hand to where a blade of one length needs it, with the body
# before the arm: the chest leans and turns toward it, then the hips move.
extends RefCounted

## How far a kneeling foot's heel comes up, in radians.
const HEEL: float = PI / 3.0
const Rig := preload("res://view/model/rig.gd")

## The furthest the chest leans beyond the stand-in's, in radians.
const LEAN: float = 0.75
## The furthest the chest turns to bring the sword shoulder forward.
const TWIST: float = 0.7
## How far short, in meters, the arm is when the chest turns its whole way to help.
const TWIST_IN: float = 0.12
## The chest turns after the hand only as far as the hand is out to one side of it.
## Nearly over the chest's middle there is no side: a centimeter there swings the
## heading by degrees, and a sword raised overhead flipped the chest 85 in a tick.
## Flat distances, in meters: no turn inside the first, where a centimeter is 6
## degrees or more and Falling Leaf's raised hand stays; all of it from the second,
## past which a centimeter is little over 2. Only the sword's own call asks for it:
## the staff fighter shows no such flip, and his arm rows were solved without it.
const OVERHEAD := Vector2(0.1, 0.25)
## The furthest the hips move toward the target, in meters, and drop.
const SHIFT: float = 0.35
const DROP: float = 0.18


## The turn to add to the trunk so that the right shoulder comes within an arm
## of wrist. The chest must be posed already.
static func lean(rig: Rig, wrist: Vector3, gentle: float = 0.0, faded: bool = false) -> Basis:
	var shoulder: Vector3 = rig.at("RightUpperArm")
	var short: Vector3 = _short(rig, shoulder, wrist)
	if short == Vector3.ZERO:
		return Basis.IDENTITY
	var pivot: Vector3 = rig.at("Hips")
	var now: Vector3 = shoulder - pivot
	var goal: Vector3 = shoulder + short - pivot
	var axis: Vector3 = now.cross(goal)
	if axis.length() < 0.0001:
		return Basis.IDENTITY
	var leant := Basis(axis.normalized(), minf(now.angle_to(goal), LEAN))
	# What leaning leaves over, a turn of the chest about its own middle adds.
	var chest: Vector3 = rig.at("UpperChest") - pivot
	var middle: Vector3 = pivot + leant * chest
	var out: Vector3 = pivot + leant * now - middle
	var toward: Vector3 = wrist - middle
	var turn: float = Vector2(out.x, -out.z).angle_to(Vector2(toward.x, -toward.z))
	# Gentle, it comes on with the need: all at once, his shoulders jump round as the
	# hand comes within an arm's length.
	turn = clampf(turn, -TWIST, TWIST) * lerpf(1.0, smoothstep(0.0, TWIST_IN, short.length()), gentle)
	if faded:
		turn *= smoothstep(OVERHEAD.x, OVERHEAD.y, Vector2(toward.x, toward.z).length())
	return Basis(Vector3.UP, turn) * leant


## How far the hips still have to move.
static func shift(rig: Rig, wrist: Vector3) -> Vector3:
	var short: Vector3 = _short(rig, rig.at("RightUpperArm"), wrist)
	var flat := Vector3(short.x, 0.0, short.z).limit_length(SHIFT)
	# Going lower lets the planted feet allow a longer step of the hips.
	return flat + Vector3.UP * clampf(short.y - flat.length() * 0.5, -DROP, 0.0)


## A leg to its ankle, the knee toward pole and no lower than low. A knee that
## would sink turns up and out; a strike that kneels low keeps it down instead and
## slides the foot: turned up, a knee a centimeter under swings far out sideways.
static func leg(rig: Rig, side: String, ankle: Vector3, pole: Vector3, low: float,
		kneels: bool) -> Vector3:
	for attempt: int in 8:
		rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", ankle, pole, Vector3.RIGHT)
		var knee: Vector3 = rig.at(side + "LowerLeg")
		if knee.y >= low:
			return pole
		if kneels:
			break
		pole += Vector3.UP * 0.15
	if not kneels:
		return pole
	var from: Vector3 = rig.at(side + "UpperLeg")
	var thigh: float = from.distance_to(rig.at(side + "LowerLeg"))
	var shin: float = rig.at(side + "LowerLeg").distance_to(rig.at(side + "Foot"))
	var down: float = minf(from.y - low, thigh)
	var flat: Vector3 = rig.at(side + "LowerLeg") - from
	flat.y = 0.0
	# A knee right under its hip says no way: the pole does.
	if flat.length() < 0.001:
		flat = Vector3(pole.x, 0.0, pole.z)
	var on: Vector3 = from + flat.normalized() * sqrt(thigh * thigh - down * down) + Vector3.DOWN * down
	rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot",
			on + (ankle - on).normalized() * shin, on - from, Vector3.RIGHT)
	return pole


## shift with its drop eased until this leg's knee, bent toward pole, is no lower
## than lowest: a knee that would sink has no way out but up behind him.
static func off_knee(rig: Rig, side: String, to: Vector3, pole: Vector3, shift: Vector3,
		lowest: float) -> Vector3:
	var from: Vector3 = rig.at(side + "UpperLeg")
	var upper: float = rig.rest(side + "UpperLeg").distance_to(rig.rest(side + "LowerLeg"))
	var lower: float = rig.rest(side + "LowerLeg").distance_to(rig.rest(side + "Foot"))
	while shift.y < 0.0:
		var line: Vector3 = to - from - shift
		var span: float = clampf(line.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
		var angle: float = acos(clampf((upper * upper + span * span - lower * lower)
				/ (2.0 * upper * span), -1.0, 1.0))
		line = line.normalized()
		var bend: Vector3 = (pole - line * pole.dot(line)).normalized()
		if from.y + shift.y + (line.y * cos(angle) + bend.y * sin(angle)) * upper >= lowest:
			break
		shift.y = minf(shift.y + 0.01, 0.0)
	return shift


static func arm(rig: Rig, side: String) -> float:
	return rig.rest(side + "UpperArm").distance_to(rig.rest(side + "LowerArm")) \
			+ rig.rest(side + "LowerArm").distance_to(rig.rest(side + "Hand"))


# What the shoulder lacks to be an arm's length from the wrist, the shrug aside.
static func _short(rig: Rig, shoulder: Vector3, wrist: Vector3) -> Vector3:
	var to: Vector3 = wrist - shoulder
	var over: float = to.length() - arm(rig, "Right") * 0.985
	return to.normalized() * over if over > 0.0 else Vector3.ZERO


## Turns a foot. A kneeling one stands on its toes: its heel comes up as the knee
## nears the floor and the shin lies along it, the knee staying where it is. A
## standing one raises and turns its heel on its toes as a strike asks, the toes
## staying where they are: heel.x is which leg, then the lift and the turn.
static func foot(rig: Rig, side: String, flat: Basis, knee_low: float, leg: int = 0,
		heel: Vector3 = Vector3.ZERO, planted: Vector3 = Vector3.INF, way: Vector3 = Vector3.ZERO) -> void:
	var turned: Basis = flat
	var toed: bool = rig.id(side + "Toes") >= 0
	var struck: bool = toed and int(heel.x) == leg and heel.y > 0.001
	if struck:
		var ball: Vector3 = flat * (rig.rest(side + "Toes") - rig.rest(side + "Foot"))
		var about := Basis(Vector3.UP, heel.z)
		turned = about * Basis((-ball).cross(Vector3.UP).normalized(), heel.y) * flat
		# A nearly straight leg says too little about which way its knee goes.
		var knee_way: Vector3 = way if planted != Vector3.INF \
				else rig.at(side + "LowerLeg") - rig.at(side + "UpperLeg")
		rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot",
				(rig.at(side + "Foot") if planted == Vector3.INF else planted)
				+ ball - turned * flat.inverse() * ball, knee_way,
				Vector3.RIGHT)
		flat = about * flat
	if toed and not struck:
		var knee: Vector3 = rig.at(side + "LowerLeg")
		var ankle: Vector3 = rig.at(side + "Foot")
		var slope: float = asin(clampf((ankle.y - knee.y) / knee.distance_to(ankle), -1.0, 1.0))
		var up: float = HEEL * (1.0 - smoothstep(knee_low + 0.12, knee_low + 0.24, knee.y)) \
				* (1.0 - smoothstep(0.35, 0.8, slope)) * smoothstep(0.7, 0.95, flat.y.y)
		var toes: Vector3 = flat * (rig.rest(side + "Toes") - rig.rest(side + "Foot"))
		if up > 0.001:
			var lifted := Basis((-toes).cross(Vector3.UP).normalized(), up)
			# The knee stays where it is: the ankle rises about it, the toes drawn back.
			var target: Vector3 = ankle + toes - lifted * toes
			var back := Vector3(ankle.x - knee.x, 0.0, ankle.z - knee.z)
			var across: float = knee.distance_squared_to(ankle) - (target.y - knee.y) * (target.y - knee.y)
			back = back.normalized() * sqrt(maxf(across, 0.0))
			rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot",
					Vector3(knee.x + back.x, target.y, knee.z + back.z),
					knee - rig.at(side + "UpperLeg"), Vector3.RIGHT)
			turned = lifted * flat
	rig.turn(side + "Foot", turned)
	if toed:
		rig.turn(side + "Toes", flat)

