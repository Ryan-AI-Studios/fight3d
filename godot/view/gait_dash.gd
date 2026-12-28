# The feet of a tap dash, and of the opening it shares with circling: the far
# leg pushes off, both feet leave the floor, the near one lands ahead and the
# body rises over it. The sword is dragged behind.
extends RefCounted

const Units := preload("res://view/units.gd")

## Ticks of the dash: the pushing foot leaves the floor, then each foot lands.
const TRAIL_LIFTS: int = 5
const LEAD_LANDS: int = 11
const TRAIL_LANDS: int = 17
## Ticks of the opening and the first of circling drawn this way.
const HIP: float = 0.62
## Meters ahead of its ready place the near foot aims while it is not yet known
## which of the two this is, the furthest it reaches, and how far past the end
## of the dash it lands.
const OPENING_REACH: float = 0.3
const REACH: float = 0.55
const OVERSHOOT: float = 0.06
## The trunk's lean toward the movement, in radians.
const TILT: float = 0.38


## Moves the two feet of a gait record on by a tick. rests are the places of the
## ready stance now, way the direction of movement, far how far the body came.
static func step(result: Dictionary, begins: bool, fighter: Dictionary, rests: Array[Vector3],
		far: float) -> void:
	var tick: int = fighter.action_tick
	var way: Vector3 = result.way
	var dashing: bool = fighter.action == "dash"
	var left: float = float(fighter.dash_left) / Units.METER
	var lead: int = 0 if way.dot(rests[0] - rests[1]) > 0.0 else 1
	var trail: int = 1 - lead
	if begins:
		_lift(result, lead, tick - 1)
		result.ahead_by = OPENING_REACH
	var aim: float = minf(left + OVERSHOOT, REACH) if dashing else OPENING_REACH
	result.ahead_by = move_toward(float(result.ahead_by) - far, aim, 0.2)
	if result.planted[trail] and tick >= TRAIL_LIFTS and tick < TRAIL_LANDS \
			and (begins or result.going[trail] == 0):
		_lift(result, trail, tick - 1)
	elif begins:
		result.going[trail] = 0
	for i: int in 2:
		if result.planted[i]:
			continue
		var at: Vector3 = result.feet[i]
		if i == trail and result.going[i] == 0:
			# Still in the air from before: down first, to push from the floor.
			at.y = move_toward(at.y, rests[i].y, 0.04)
			result.feet[i] = at
			result.planted[i] = is_equal_approx(at.y, rests[i].y)
			continue
		var lands: int = LEAD_LANDS if i == lead else TRAIL_LANDS
		var from: float = result.lift_at[i]
		var part: float = clampf((tick - from) / maxf(lands - from, 1.0), 0.0, 1.0)
		var start: Vector3 = result.lift_from[i]
		var ahead: float = float(result.ahead_by) if i == lead else (left if dashing else 0.0)
		var foot: Vector3 = start.lerp(rests[i] + way * ahead, smoothstep(0.0, 1.0, part))
		var height: float = 0.08 if i == lead else 0.13
		foot.y = rests[i].y + height * pow(maxf(sin(PI * part), 0.0), 0.5) \
				+ (start.y - rests[i].y) * (1.0 - part)
		result.feet[i] = foot
		result.planted[i] = part >= 1.0


static func _lift(result: Dictionary, i: int, at_tick: int) -> void:
	result.planted[i] = false
	result.lift_from[i] = result.feet[i]
	result.lift_at[i] = float(at_tick)
	result.going[i] = 1
	result.settling[i] = false


## Low through the stride, then up over the foot that has landed.
static func hip(tick: int) -> float:
	return HIP if tick <= LEAD_LANDS else 0.74


## Holds the sword out behind a movement. way is its direction as the body sees
## it, drag how far the sword has been let go, 0 to 1.
static func trail_sword(shape: Dictionary, way: Vector3, drag: float, height: float) -> void:
	var hand: Vector3 = Vector3(0.16, height * 0.46, 0.0) - way * 0.28
	var blade: Vector3 = Vector3(0.15, -0.12, 0.0) - way
	shape.hand = (shape.hand as Vector3).lerp(hand, drag)
	shape.blade = (shape.blade as Vector3).normalized().slerp(blade.normalized(), drag)
