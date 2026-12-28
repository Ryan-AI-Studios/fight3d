# The model's sword is one length, so where a cut lands farther than its arms can
# take it, the whole fighter steps in: the front foot first and lifted, the hips
# with it, the rear foot after, and back the same way. Feet never slide.
extends RefCounted

## A blow this far ahead or farther is stepped into.
const FROM: float = 1.7
const MOST: float = 1.0
## Moves that are lunges whatever the distance: they step at least this far, as
## long as there is this much room left before the opponent.
const LUNGES: Array[String] = ["Long Thrust", "Storm Lunge"]
const DEEP: float = 0.55
const ROOM: float = 1.2
## The rear foot follows by what the step has beyond this.
const SPREAD: float = 0.4
const LIFT: float = 0.08
## How far the hips drop over a full step.
const DROP: float = 0.2
## The most the hips gain in one tick, and the fewest ticks a step takes.
const PER_TICK: float = 0.11
const FEWEST: float = 6.0
## Where along the blade, from the hand, a blow aims to meet the body, and the
## most the hand draws back for one nearer than that.
const SWEET: float = 0.75
const BACK: float = 0.0
## Moves made with the sword hand alone, and how far the trunk turns to send it.
const ONE_HANDED: Array[String] = ["Storm Lunge"]
const TURN: float = 0.45

## How far the step goes, in meters, and how much of it is taken, 0 to 1.
var length: float = 0.0
var part: float = 0.0
var one_handed: bool = false
var _contact: Vector3 = Vector3.INF


## contact is where the blow lands in the stand-in's space, or INF for none.
func at(move: Dictionary, time: float, contact: Vector3) -> void:
	part = 0.0
	_contact = contact
	one_handed = false
	if contact == Vector3.INF:
		length = 0.0
		return
	var start: float = float(move.start) - 1.0
	var far: float = clampf(Vector2(contact.x, contact.z).length() - FROM, 0.0, MOST)
	if LUNGES.has(String(move.name)):
		far = maxf(far, clampf(Vector2(contact.x, contact.z).length() - ROOM, 0.0, DEEP))
	# Set in the wind-up and kept, so that an opponent knocked away drags nobody after.
	if time <= start - _ticks(far, start) or length == 0.0 and time < start:
		length = far
	var ticks: float = _ticks(length, start)
	var up: float = smoothstep(start - ticks, start, time)
	var held: float = start + float(move.live) + 2.0
	var down: float = 1.0 - smoothstep(held, maxf(float(move.total) - 1.0, held + 1.0), time)
	part = minf(up, down)
	one_handed = ONE_HANDED.has(String(move.name)) and part > 0.2


## How far out from the stand-in's hand the model's goes along the blade, where
## beyond is what the stand-in's blade has over the model's. The stand-in draws
## its blade as long as the blow reaches, so the hand follows only as far as it
## takes to meet the body there.
func hand_out(hand: Vector3, along: Vector3, beyond: float) -> float:
	if _contact == Vector3.INF or beyond <= 0.0:
		return beyond
	var to: Vector3 = _contact - hand
	var toward: float = maxf(along.dot(to.normalized()), 0.0)
	return minf(beyond, maxf(to.length() - SWEET, -BACK) * toward)


# A smooth step is half again as fast in its middle as on average.
static func _ticks(far: float, start: float) -> float:
	return minf(maxf(ceilf(1.5 * far / PER_TICK), FEWEST), maxf(start, 1.0))


## Moves a stand-in's joints along the step.
func into(joints: Dictionary) -> void:
	if one_handed:
		var trunk: Transform3D = joints.trunk
		trunk.basis = Basis(Vector3.UP, TURN * part) * trunk.basis
		joints.trunk = trunk
	if length <= 0.0 or part <= 0.0:
		return
	var body := Vector3(length * part, -DROP * minf(length * 1.6, 1.0) * part, 0.0)
	for key: String in ["hips", "trunk", "head", "sword"]:
		var at_now: Transform3D = joints[key]
		at_now.origin += body
		joints[key] = at_now
	var ankles: Array = (joints.ankles as Array).duplicate()
	var knees: Array = (joints.knees as Array).duplicate()
	var legs: Array = (joints.legs as Array).duplicate()
	var front: int = 0 if (ankles[0] as Vector3).x > (ankles[1] as Vector3).x else 1
	for i: int in 2:
		var far: float = length if i == front else maxf(length - SPREAD, 0.0)
		var done: float = smoothstep(0.0, 0.7, part) if i == front else smoothstep(0.4, 1.0, part)
		var step := Vector3(far * done, LIFT * sqrt(maxf(sin(PI * done), 0.0)) * minf(far * 4.0, 1.0), 0.0)
		ankles[i] = (ankles[i] as Vector3) + step
		legs[i] = (legs[i] as Vector3) + body
		knees[i] = (knees[i] as Vector3) + (body + step) * 0.5
	joints.off_hand = (joints.off_hand as Vector3) + body
	joints.ankles = ankles
	joints.knees = knees
	joints.legs = legs
