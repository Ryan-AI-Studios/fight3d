# Where one fighter's feet are while standing, stepping and running. The legs go
# round by how far the body has come between states, and a planted foot keeps its
# place in the world. It reads states and writes nothing.
# It remembers the last two ticks. The same tick seen again changes nothing, and
# any tick but the next one starts over from the state given.
extends RefCounted

const Units := preload("res://view/units.gd")
const Movement := preload("res://sim/movement.gd")
const Actions := preload("res://sim/actions.gd")
const Dash := preload("res://sim/dash.gd")
const GaitDash := preload("res://view/gait_dash.gd")

## Meters. An ankle is this high when its sole is on the floor.
const ANKLE: float = 0.031
## Half the width between the hip joints.
const HIP_SIDE: float = 0.105
## The ready stance: forward and sideways of each foot from the body.
const REST: Array[Vector2] = [Vector2(0.06, -HIP_SIDE), Vector2(-0.18, HIP_SIDE)]
const STAND_HIP: float = 0.7875
const RUN_HIP: float = 0.74
const STAND_LEAN: float = 0.08
## Ground a foot covers while planted, and the furthest it may trail its hip.
const CONTACT: float = 0.74
const REACH: float = 0.40
## Steps a second while running: this many, and more with speed in m/s.
const CADENCE: float = 1.2
const CADENCE_PER_SPEED: float = 0.385
## Ticks a standing foot takes to step back into the ready stance.
const SETTLE_TICKS: int = 6
## The tick of a step on which the leading foot lands.
const LEAD_LANDS: int = 9
## A foot still in the air as a step begins is put down in this many ticks.
const DROP_TICKS: int = 3
const DROPPING: int = -1

var _current: Dictionary = {}
var _previous: Dictionary = {}


## Takes the next state. Call once for every tick.
func observe(fighter: Dictionary, rules: Dictionary, tick: int) -> void:
	if not _current.is_empty():
		if tick == int(_current.tick) or (not _previous.is_empty() and tick == int(_previous.tick)):
			return
	var last: Dictionary = _current if not _current.is_empty() and tick == int(_current.tick) + 1 \
			else {}
	_previous = last
	_current = _next(last, fighter, rules, tick)


## The record of one of the last two ticks. Its "feet" are two places in the
## world, or it has none when the pose moves the legs itself.
func record(tick: int) -> Dictionary:
	if not _previous.is_empty() and tick == int(_previous.tick):
		return _previous
	return _current


static func is_walking(fighter: Dictionary) -> bool:
	return fighter.attack == "" and int(fighter.y) == 0 \
			and fighter.action in [Actions.IDLE, Actions.STEP, Actions.DASH, Actions.RUN, Actions.GUARD]


static func _next(last: Dictionary, fighter: Dictionary, rules: Dictionary, tick: int) -> Dictionary:
	var at: Vector3 = Units.point(fighter.x, 0.0, fighter.z)
	var result: Dictionary = {"tick": tick, "at": at}
	if not is_walking(fighter):
		# Kept through a move, so that it can start from where the legs were.
		if last.has("feet"):
			result.entry = _local(last)
		elif last.has("entry"):
			result.entry = last.entry
		GaitDash.let_go(result, last)
		if fighter.action == Actions.LAND:
			result.low = RUN_HIP - 0.09
		return result
	var facing: float = Units.radians(fighter.facing)
	var body: Dictionary = {"at": at, "ahead": Vector3(cos(facing), 0.0, sin(facing)),
			"side": Vector3(-sin(facing), 0.0, cos(facing))}
	result.ahead = body.ahead
	result.side = body.side
	if not last.has("feet"):
		result.merge({"feet": [_rest(body, 0), _rest(body, 1)], "planted": [true, true],
				"hip": last.get("low", STAND_HIP), "lean": STAND_LEAN, "running": false, "stepping": false, "phase": 0.0,
				"lift_from": [Vector3.ZERO, Vector3.ZERO], "lift_rel": [Vector3.ZERO, Vector3.ZERO], "lift_at": [0.0, 0.0], "going": [0, 0],
				"settling": [false, false], "dashing": false, "way": Vector3.ZERO, "lead": 0, "ahead_by": 0.0, "tilt": float(last.get("tilt", 0.0)),
				"drag": last.get("drag", Vector3.ZERO)})
		return result
	for key: String in ["feet", "planted", "lift_from", "lift_rel", "lift_at", "going", "settling"]:
		result[key] = (last[key] as Array).duplicate()
	result.phase = last.phase
	result.merge({"way": last.way, "lead": last.lead, "ahead_by": last.ahead_by})
	var moved: Vector3 = at - (last.at as Vector3)
	var distance: float = moved.length()
	var action: String = fighter.action
	result.dashing = action == Actions.DASH or (action == Actions.STEP and Dash.plain(fighter.move))
	result.stepping = action == Actions.STEP and not result.dashing and distance > 0.0005
	var hip: float = STAND_HIP
	var lean: float = STAND_LEAN
	result.running = action == Actions.RUN and distance > 0.005
	var tilt: float = 0.0
	var drag: float = 0.0
	if result.dashing:
		var begins: bool = not last.dashing or (action == Actions.STEP and int(fighter.action_tick) == 1)
		GaitDash.aim(result, begins, fighter, moved)
		GaitDash.step(result, begins, fighter, [_rest(body, 0), _rest(body, 1)], distance)
		var carried: Vector3 = GaitDash.carry(fighter, rules.fighters[int(fighter.who)].movement,
				(result.way as Vector3).dot(body.side), RUN_HIP)
		hip = carried.x
		tilt = carried.y
		drag = carried.z
	elif result.running:
		var way: Vector3 = moved / distance
		_run(result, last, body, way, distance)
		hip = RUN_HIP + 0.035 * _flight(result.phase, distance)
		var forward: float = way.dot(body.ahead)
		lean = 0.16 * forward if forward > 0.0 else 0.08 * forward
	elif result.stepping:
		_step(result, fighter, rules, body, moved / distance, not last.stepping)
		hip = RUN_HIP
		lean = STAND_LEAN + 0.06 * (moved / distance).dot(body.ahead)
	else:
		_settle(result, body)
	result.hip = move_toward(float(last.hip), hip, 0.045 if result.dashing else 0.02)
	result.tilt = move_toward(float(last.tilt), tilt, 0.08)
	# The sword is dragged toward one side, so turning round passes through rest.
	var swept: Vector3 = (result.way as Vector3) * drag
	result.drag = (last.get("drag", Vector3.ZERO) as Vector3).move_toward(swept, 0.3)
	result.lean = move_toward(float(last.lean), lean, 0.035)
	return result


# A record's feet, hips and trunk as seen from the body.
static func _local(record: Dictionary) -> Dictionary:
	var feet: Array[Vector3] = []
	for foot: Vector3 in record.feet:
		var from: Vector3 = foot - (record.at as Vector3)
		feet.append(Vector3(from.dot(record.ahead), from.y, from.dot(record.side)))
	return {"feet": feet, "hip": record.hip, "lean": record.lean}


static func _rest(body: Dictionary, i: int) -> Vector3:
	return (body.at as Vector3) + (body.ahead as Vector3) * REST[i].x \
			+ (body.side as Vector3) * REST[i].y + Vector3.UP * ANKLE


# Flat distance of a foot from the hip it hangs from.
static func _trail(body: Dictionary, i: int, foot: Vector3) -> float:
	var hip: Vector3 = (body.at as Vector3) + (body.side as Vector3) * REST[i].y
	return Vector2(foot.x - hip.x, foot.z - hip.z).length()


static func _lift(result: Dictionary, body: Dictionary, i: int, at_phase: float) -> void:
	result.planted[i] = false
	result.lift_from[i] = result.feet[i]
	result.lift_rel[i] = (result.feet[i] as Vector3) - (body.at as Vector3)
	result.lift_at[i] = at_phase
	result.going[i] = 0
	result.settling[i] = false


static func _run(result: Dictionary, last: Dictionary, body: Dictionary, way: Vector3,
		distance: float) -> void:
	var speed: float = distance * 60.0
	var stride: float = speed / (CADENCE + CADENCE_PER_SPEED * speed)
	var duty: float = minf(CONTACT / (2.0 * stride), 0.45)
	var contact: float = duty * 2.0 * stride
	if not last.running:
		# The foot further back leaves first, and the other stays where it is.
		var rear: int = 0 if way.dot(result.feet[0]) < way.dot(result.feet[1]) else 1
		result.phase = fposmod(duty * 0.5 - 0.5 * (1 - rear), 1.0)
		result.planted[1 - rear] = true
		result.feet[1 - rear] = Vector3(result.feet[1 - rear].x, ANKLE, result.feet[1 - rear].z)
		_lift(result, body, rear, fposmod(float(result.phase) + 0.5 * rear, 1.0))
	var before: float = result.phase
	result.phase = fposmod(before + distance / (2.0 * stride), 1.0)
	# Sideways, the feet pass each other: one ahead of the line and one behind.
	var sideways: float = way.dot(body.side)
	for i: int in 2:
		var u: float = fposmod(float(result.phase) + 0.5 * i, 1.0)
		var trailing: bool = sideways * REST[i].y < 0.0
		var spot: Vector3 = (body.at as Vector3) + (body.side as Vector3) * REST[i].y \
				+ (body.ahead as Vector3) * absf(sideways) * (0.14 if trailing else -0.05) \
				+ Vector3.UP * ANKLE
		if result.planted[i]:
			if u >= duty or _trail(body, i, result.feet[i]) > REACH:
				_lift(result, body, i, u)
		elif u < fposmod(before + 0.5 * i, 1.0):
			result.planted[i] = true
			result.feet[i] = spot + way * (contact * 0.5 - u * 2.0 * stride)
		if not result.planted[i]:
			var from: float = result.lift_at[i]
			var part: float = clampf((u - from) / maxf(1.0 - from, 0.01), 0.0, 1.0)
			# Swung beside the body, not from the spot left behind, so that the
			# leg folds and comes through instead of trailing stretched out.
			var start: Vector3 = (body.at as Vector3) + (result.lift_rel[i] as Vector3)
			var foot: Vector3 = start.lerp(spot + way * contact * 0.5,
					smoothstep(0.0, 1.0, pow(part, 0.8)))
			# The heel kicks up behind, then the foot reaches out ahead.
			foot -= way * 0.26 * sin(TAU * part) * sin(PI * part)
			var forward: float = maxf(way.dot(body.ahead), 0.0)
			foot.y = ANKLE + lerpf(0.13, 0.32, forward) * _rise(part) \
					+ (start.y - ANKLE) * (1.0 - part)
			result.feet[i] = foot


# 0 while a foot is down, rising to 1 halfway through the time neither is.
static func _flight(phase: float, distance: float) -> float:
	var speed: float = distance * 60.0
	var down: float = minf(CONTACT * (CADENCE + CADENCE_PER_SPEED * speed) / speed, 0.9)
	var within: float = fposmod(phase * 2.0, 1.0)
	return sin(PI * (within - down) / (1.0 - down)) if within > down else 0.0


# A running foot's height through its swing: low at first, so that the leg that
# pushed off is still long as it leaves.
static func _rise(part: float) -> float:
	return pow(maxf(sin(PI * pow(part, 0.75)), 0.0), 0.65)


# Height through a swing, 0 to 1 and back: off the floor at once, so that a sole
# is never seen dragging along it.
static func _arc(part: float) -> float:
	return pow(maxf(sin(PI * part), 0.0), 0.5)


# In a sidestep the leading foot goes out wide and the other follows it in,
# each to its place in the ready stance where the step will end.
static func _step(result: Dictionary, fighter: Dictionary, rules: Dictionary, body: Dictionary,
		way: Vector3, begins: bool) -> void:
	var tick: int = fighter.action_tick
	var movement: Dictionary = rules.fighters[int(fighter.who)].movement
	var percent: int = Movement._step_percent(movement, fighter.move)
	var left: float = 0.0
	for i: int in range(tick, movement.step_units.size()):
		left += float(movement.step_units[i]) * percent / 100.0 / Units.METER
	var lead: int = 0 if way.dot(body.side) * REST[0].y + way.dot(body.ahead) * REST[0].x \
			> way.dot(body.side) * REST[1].y + way.dot(body.ahead) * REST[1].x else 1
	if begins or tick == 1:
		_lift(result, body, lead, float(tick - 1))
		# The other foot has not followed yet, whatever it did last time. Still in
		# the air, it comes down where it is before it does.
		var other: int = 1 - lead
		result.going[other] = 0
		if not result.planted[other]:
			_lift(result, body, other, float(tick - 1))
			result.going[other] = DROPPING
	for i: int in 2:
		var lands: int = LEAD_LANDS if i == lead else movement.step_units.size() - 1
		if result.planted[i]:
			var waits: bool = i != lead and tick < lands and _trail(body, i, result.feet[i]) > REACH
			if waits or (i != lead and tick >= LEAD_LANDS and result.going[i] == 0):
				_lift(result, body, i, float(tick - 1))
		if not result.planted[i] and int(result.going[i]) == DROPPING:
			var down: float = clampf((tick - float(result.lift_at[i])) / DROP_TICKS, 0.0, 1.0)
			var from_there: Vector3 = result.lift_from[i]
			result.feet[i] = Vector3(from_there.x, lerpf(from_there.y, ANKLE, down), from_there.z)
			if down >= 1.0:
				result.planted[i] = true
				result.going[i] = 0
		elif not result.planted[i]:
			var target: Vector3 = _rest(body, i) + way * left
			var from: float = result.lift_at[i]
			var part: float = clampf((tick - from) / maxf(lands - from, 1.0), 0.0, 1.0)
			var start: Vector3 = result.lift_from[i]
			var foot: Vector3 = start.lerp(target, smoothstep(0.0, 1.0, part))
			foot.y = ANKLE + 0.1 * _arc(part) + (start.y - ANKLE) * (1.0 - part)
			result.feet[i] = foot
			result.going[i] = 1
			if part >= 1.0:
				result.planted[i] = true


# Standing: each foot out of place steps back, one at a time unless both are
# already off the floor.
static func _settle(result: Dictionary, body: Dictionary) -> void:
	for i: int in 2:
		if result.planted[i]:
			var off: float = Vector2(result.feet[i].x - _rest(body, i).x,
					result.feet[i].z - _rest(body, i).z).length()
			var other_down: bool = result.planted[1 - i]
			if (off > 0.07 and other_down) or _trail(body, i, result.feet[i]) > REACH:
				_lift(result, body, i, 0.0)
		if not result.planted[i]:
			# A count of ticks on the way, from where it was lifted. A foot that
			# a run or a step had in the air starts over from where it is.
			var ticks: int = int(result.going[i]) + 1
			if not result.settling[i]:
				_lift(result, body, i, 0.0)
				result.settling[i] = true
				ticks = 1
			result.going[i] = ticks
			var part: float = clampf(float(ticks) / SETTLE_TICKS, 0.0, 1.0)
			var start: Vector3 = result.lift_from[i]
			var foot: Vector3 = start.lerp(_rest(body, i), smoothstep(0.0, 1.0, part))
			foot.y = lerpf(start.y, ANKLE, part) + 0.07 * _arc(part)
			result.feet[i] = foot
			if part >= 1.0:
				result.planted[i] = true
