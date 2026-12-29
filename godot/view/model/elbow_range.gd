# Where an elbow can be: with the hand below the shoulder it hangs, or goes out
# to the side to about 80 degrees, never above the shoulder and never before the
# line from shoulder to hand. Plain points and the chest's turn in, so that any
# fighter and any test can ask. chest turns the rest pose, which faces +X with
# the right side at +Z; side is -1 for the left arm and 1 for the right.
extends RefCounted

## The range holds fully with the hand this far under the shoulder, in meters,
## and not at all at shoulder height.
const FULL_BELOW: float = 0.15
## The most the upper arm is raised from hanging, in radians.
const RAISED: float = PI * 4.0 / 9.0
## An elbow nearer its arm's line than this is straight, and has no way of its own.
const STRAIGHT: float = 0.03
const BENT: float = 0.08
## How many turns each way are tried.
const STEPS: int = 36


## How much the range asks of an arm: none with the hand up, or the body over.
static func weight(shoulder: Vector3, hand: Vector3, chest: Basis) -> float:
	return (1.0 - smoothstep(-FULL_BELOW, 0.0, hand.y - shoulder.y)) \
			* smoothstep(0.2, 0.6, (chest * Vector3.UP).normalized().y)


## How far the elbow is outside the range, in meters: above the highest it may
## be, before the line, and in toward the body: inside both the line and where it
## would hang, so that a hand held wide does not count against an elbow below.
static func outside(shoulder: Vector3, elbow: Vector3, hand: Vector3, chest: Basis,
		side: float) -> Vector3:
	var line: Vector3 = (hand - shoulder).normalized()
	var off: Vector3 = elbow - shoulder
	off -= line * off.dot(line)
	var by: float = weight(shoulder, hand, chest) * smoothstep(STRAIGHT, BENT, off.length())
	return _over(shoulder, elbow, off, chest, side) * by


## The way the elbow goes off the arm's line: toward, turned round the line only
## as far as brings the elbow into the range, or as near to it as this arm can
## come. upper and lower are the arm's bones.
static func pole(shoulder: Vector3, hand: Vector3, chest: Basis, side: float, toward: Vector3,
		upper: float, lower: float) -> Vector3:
	var by: float = weight(shoulder, hand, chest)
	var line: Vector3 = (hand - shoulder).normalized()
	var asked: Vector3 = toward - line * toward.dot(line)
	if by <= 0.0 or asked.length_squared() < 1e-8:
		return toward
	asked = asked.normalized()
	var span: float = clampf(shoulder.distance_to(hand), absf(upper - lower) + 0.001,
			upper + lower - 0.001)
	var along: float = (upper * upper + span * span - lower * lower) / (2.0 * span)
	var off: float = sqrt(maxf(upper * upper - along * along, 0.0))
	var middle: Vector3 = shoulder + line * along
	var outside_by := func(turn: float) -> float:
		var way: Vector3 = asked.rotated(line, turn)
		var over: Vector3 = _over(shoulder, middle + way * off, way * off, chest, side)
		return maxf(over.x, maxf(over.y, over.z))
	if outside_by.call(0.0) <= 0.0:
		return asked
	# Toward hanging first, so that two ways as near are not chosen between at
	# random.
	var hang: Vector3 = chest * Vector3(-0.5, -1.0, 0.6 * side)
	var first: float = -1.0 if asked.signed_angle_to(hang - line * hang.dot(line), line) < 0.0 else 1.0
	var nearest: float = 0.0
	var least: float = INF
	for step: int in range(1, STEPS + 1):
		for sign_of: float in [first, -first]:
			var turn: float = sign_of * PI * step / STEPS
			var far: float = outside_by.call(turn)
			if far <= 0.0:
				var out: float = sign_of * PI * (step - 1) / STEPS
				for half: int in 8:
					var between: float = (out + turn) * 0.5
					if outside_by.call(between) <= 0.0:
						turn = between
					else:
						out = between
				return asked.rotated(line, turn * by)
			# Where nothing fits, the least fault, and of those the least turn.
			var cost: float = far + absf(turn) * 0.01
			if cost < least:
				least = cost
				nearest = turn
	return asked.rotated(line, nearest * by)


static func _over(shoulder: Vector3, elbow: Vector3, off: Vector3, chest: Basis,
		side: float) -> Vector3:
	var upper: float = shoulder.distance_to(elbow)
	var forward: Vector3 = (chest * Vector3.RIGHT).normalized()
	var outward: Vector3 = (chest * Vector3(0.0, 0.0, side)).normalized()
	return Vector3(maxf(elbow.y - shoulder.y + upper * cos(RAISED), 0.0),
			maxf(off.dot(forward), 0.0),
			maxf(minf(-off.dot(outward), -(elbow - shoulder).dot(outward)), 0.0))
