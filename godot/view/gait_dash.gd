# The feet of a tap dash, and of the opening it shares with circling: the far
# leg drives, neither foot is down for a moment, the near one reaches ahead and
# takes the weight. The sword is dragged behind.
extends RefCounted

const Units := preload("res://view/units.gd")
const Intent := preload("res://sim/intent.gd")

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


## Which way the dash goes. Held in place as it starts, it is the way that was
## asked for, never that of an earlier dash.
static func aim(result: Dictionary, begins: bool, fighter: Dictionary, moved: Vector3) -> void:
	if moved.length() > 0.002:
		result.way = moved.normalized()
	elif begins:
		var heading: float = Units.radians(Intent.heading(fighter.move, fighter.facing, fighter.up_side))
		result.way = Vector3(cos(heading), 0.0, sin(heading))


## Moves the two feet of a gait record on by a tick. rests are the places of the
## ready stance now, way the direction of movement, far how far the body came.
static func step(result: Dictionary, begins: bool, fighter: Dictionary, rests: Array[Vector3],
		far: float) -> void:
	var tick: int = fighter.action_tick
	var way: Vector3 = result.way
	var dashing: bool = fighter.action == "dash"
	var left: float = float(fighter.dash_left) / Units.METER
	# Chosen once, so that the feet never change parts in mid stride.
	if begins:
		result.lead = 0 if way.dot(rests[0] - rests[1]) > 0.0 else 1
	var lead: int = result.lead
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


## The hips' height, the trunk's lean to the side and how far the sword is let
## go. side is how much of the movement is to the body's side. A direction held
## past the time to let go is circling, though the feet finish the stride.
static func carry(fighter: Dictionary, movement: Dictionary, side: float,
		upright: float) -> Vector3:
	var tick: int = fighter.action_tick
	if fighter.action != "dash" and tick > int(movement.dash_decide_ticks):
		return Vector3(upright, 0.0, 0.0)
	# Low through the stride; then up over the near foot, and the sword coming back.
	var landed: bool = tick > LEAD_LANDS
	return Vector3(0.74 if landed else HIP, TILT * side * (0.3 if landed else 1.0),
			0.0 if tick > LEAD_LANDS + 2 else 1.0)


## Whatever a dash is left by takes the trunk's lean and the sword from where
## they were, over a few ticks, instead of from upright at once.
static func let_go(result: Dictionary, last: Dictionary) -> void:
	result.tilt = move_toward(float(last.get("tilt", 0.0)), 0.0, 0.08)
	result.drag = (last.get("drag", Vector3.ZERO) as Vector3).move_toward(Vector3.ZERO, 0.2)


## Holds the sword out behind a movement. drag is its direction as the body sees
## it, as long as the sword has been let go, up to 1.
static func trail_sword(shape: Dictionary, drag: Vector3, height: float) -> void:
	var amount: float = minf(drag.length(), 1.0)
	if amount <= 0.001:
		return
	var way: Vector3 = drag.normalized()
	var hand: Vector3 = Vector3(0.16, height * 0.46, 0.0) - way * 0.28
	var blade: Vector3 = Vector3(0.15, -0.12, 0.0) - way
	shape.hand = (shape.hand as Vector3).lerp(hand, amount)
	shape.blade = (shape.blade as Vector3).normalized().slerp(blade.normalized(), amount)
