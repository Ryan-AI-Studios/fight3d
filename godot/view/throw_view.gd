# Where a throw is drawn. The rules hold the two up to a meter and more apart and
# move them at once; on screen the held one is drawn up to the grip, goes over
# the thrower's hip and lands on its back, and the thrower turns along. Nothing
# here changes a state.
extends RefCounted

const Units := preload("res://view/units.gd")
const Throws := preload("res://sim/throws.gd")
const Reactions := preload("res://sim/reactions.gd")

## Meters between the two while one holds the other.
const GRIP: float = 0.62
## Ticks to draw up to the grip, and to let go of it.
const CLOSE: float = 4.0
const LET_GO: float = 6.0
## How high and how far to the thrower's side the body's middle goes.
const OVER: float = 0.45
const ASIDE: float = 0.45

## Ticks of the flight: those of a fall, so that the back meets the floor on the
## tick its effect plays.
var flight: float = 20.0
## Per holder, as of the last tick of the hold: where each was drawn.
var _from: Array = [{}, {}]


## Call with every state, in order.
func observe(state: Dictionary) -> void:
	for i: int in 2:
		var holder: Dictionary = state.fighters[i]
		if holder.action != Throws.HOLD:
			# A later break, without a hold seen, must not use this one.
			if not holder.action in [Throws.TOSS, Throws.BROKE]:
				_from[i] = {}
			continue
		var held: Dictionary = state.fighters[1 - i]
		var at: Vector3 = _point(holder)
		var other: Vector3 = _point(held)
		var drawn: Vector3 = drawn_up(at, other, float(held.action_tick) / CLOSE)
		_from[i] = {"holder": at, "held": drawn, "gap": drawn - other,
				"yaw": -Units.radians(holder.facing)}


## The held one's place, closed up to the grip as far as part says.
static func drawn_up(holder: Vector3, held: Vector3, part: float) -> Vector3:
	var away := Vector3(held.x - holder.x, 0.0, held.z - holder.z)
	var near: Vector3 = holder + away.limit_length(GRIP)
	return held.lerp(Vector3(near.x, held.y, near.z), clampf(part, 0.0, 1.0))


## Changes what is drawn of one fighter for this frame. drawn holds "at", "yaw"
## and, for a body in flight, "middle" (where it is in the world) and "turn".
## time is the fighter's action tick with its fraction, other_time the other's.
func place(drawn: Dictionary, fighter: Dictionary, other: Dictionary, index: int,
		time: float, other_time: float, height: float) -> void:
	var at: Vector3 = drawn.at
	if fighter.action == Throws.HELD:
		drawn.at = drawn_up(_point(other), at, time / CLOSE)
	elif fighter.action == Throws.BROKE and not _from[1 - index].is_empty():
		drawn.at = at + (_from[1 - index].gap as Vector3) * clampf(1.0 - time / LET_GO, 0.0, 1.0)
	elif fighter.action == Reactions.FALL and other.action == Throws.TOSS \
			and not _from[1 - index].is_empty():
		_fly(drawn, _from[1 - index], other_time, height)
	elif fighter.action == Throws.TOSS and not _from[index].is_empty():
		var part: float = smoothstep(0.0, 1.0, time / flight)
		var from: float = _from[index].yaw
		# The facing of the state, not the blend toward it, which crosses halfway.
		var turned: float = wrapf(-Units.radians(fighter.facing) - from, -PI, PI)
		# Right round for a throw to the far side, and a twist of the hips for one
		# that keeps the sides.
		if absf(turned) > PI * 0.5:
			drawn.yaw = from - PI * part
		else:
			drawn.yaw = float(drawn.yaw) - sin(PI * part) * 0.7


# The body's middle goes from where it was held, up and past the thrower's side,
# to where it lies, turning head over heels to come down on its back.
func _fly(drawn: Dictionary, from: Dictionary, time: float, height: float) -> void:
	var part: float = clampf(time / flight, 0.0, 1.0)
	var eased: float = smoothstep(0.0, 1.0, part)
	var basis := Basis(Vector3.UP, float(drawn.yaw))
	var lying: Vector3 = (drawn.at as Vector3) + basis * Vector3(-height * 0.1, 0.15, 0.0)
	var start: Vector3 = (from.held as Vector3) + Vector3.UP * height * 0.5
	var side: Vector3 = Basis(Vector3.UP, float(from.yaw)) * Vector3.BACK
	var arc: float = sin(PI * eased)
	drawn.middle = start.lerp(lying, eased) + Vector3.UP * OVER * arc + side * ASIDE * arc
	drawn.turn = -PI * 1.5 * eased


static func _point(fighter: Dictionary) -> Vector3:
	return Units.point(fighter.x, fighter.y, fighter.z)
