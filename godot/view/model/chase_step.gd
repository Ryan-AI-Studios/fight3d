# The quick low steps of a strike that goes after a launched opponent. The body
# is moved by the match; here one foot at a time is left where it stands on the
# floor while the other goes past it, by the distance the body really covered
# beyond the move's own travel. Over once the wind-up is, and the feet are
# gathered in with a small hop.
extends RefCounted

const Units := preload("res://view/units.gd")

## Meters the body goes while each foot steps once, and how high a foot comes.
const STRIDE: float = 0.6
const LIFT: float = 0.07
## The hips come down this far in full stride.
const DROP: float = 0.06
## Meters a tick under this are the match's rounding, not a chase.
const LEAST: float = 0.01
## Share of a left-over stance gathered in each tick.
const GATHER: float = 0.17
## A foot this far off the floor is kicking and is left alone.
const AIRBORNE: float = 0.4

var _covered: float = 0.0
var _left: Array[float] = [0.0, 0.0]
var _keep: float = 0.0
var _still: float = 0.0
var _at: Vector3 = Vector3.INF
var _clock: float = 0.0
var _time: float = 0.0


func reset() -> void:
	_covered = 0.0
	_left = [0.0, 0.0]
	_keep = 0.0
	_still = 0.0
	_at = Vector3.INF


## body is where the fighter is drawn, move the attack being made or {}, time its
## attack tick and clock the match's tick.
func see(body: Transform3D, move: Dictionary, time: float, clock: float) -> void:
	if clock < _clock - 1.0:
		reset()
	var passed: float = 0.0 if _at == Vector3.INF else clampf(clock - _clock, 0.0, 4.0)
	var gone: float = 0.0 if passed == 0.0 else (body.origin - _at).dot(body.basis.x)
	var winding: bool = not move.is_empty() and time <= float(move.start)
	if winding:
		gone -= float(move.travel) / Units.METER / float(move.start) * passed
	# Another strike, or this one's wind-up over: what stance there is stays put.
	if _covered > 0.0 and (not winding or time < _time - 0.5):
		_left = [_stance(0), _stance(1)]
		_keep = 1.0
		_covered = 0.0
	var stepping: bool = winding and gone > LEAST * passed and passed > 0.0
	if stepping:
		_covered += gone
		_still = 0.0
	else:
		# A foot caught in the air is put down; a freeze passes no time.
		_still = move_toward(_still, 1.0, 0.34 * passed)
		_keep = move_toward(_keep, 0.0, GATHER * passed)
	_at = body.origin
	_clock = clock
	_time = time


# How far ahead of its place foot i stands for the distance covered so far.
func _stance(i: int) -> float:
	var half: float = STRIDE * 0.5
	var into: float = fmod(_covered, STRIDE)
	var own: float = clampf(into - half * i, 0.0, half) * 2.0
	return own - into + _left[i] * _keep


## Moves a stand-in's joints into the step.
func into(joints: Dictionary) -> void:
	if _covered <= 0.0 and _keep <= 0.0:
		return
	var half: float = STRIDE * 0.5
	var within: float = fmod(_covered, STRIDE)
	var wide: float = maxf(absf(_stance(0)), absf(_stance(1))) / half
	var down := Vector3(0.0, -DROP * minf(wide, 1.0), 0.0)
	for key: String in ["hips", "trunk", "head", "sword"]:
		var at: Transform3D = joints[key]
		at.origin += down
		joints[key] = at
	joints.off_hand = (joints.off_hand as Vector3) + down
	var ankles: Array = (joints.ankles as Array).duplicate()
	var knees: Array = (joints.knees as Array).duplicate()
	var legs: Array = (joints.legs as Array).duplicate()
	var front: int = 0 if (ankles[0] as Vector3).x > (ankles[1] as Vector3).x else 1
	for i: int in 2:
		var which: int = 0 if i == front else 1
		var swing: float = (within - half * which) / half
		var up: float = 0.0
		if _covered > 0.0 and swing > 0.0 and swing < 1.0:
			up = LIFT * sin(PI * swing) * (1.0 - _still)
		up += LIFT * 0.5 * sin(PI * _keep) if absf(_left[which]) > 0.02 else 0.0
		var share: float = clampf(1.0 - ((ankles[i] as Vector3).y - 0.15) / AIRBORNE, 0.0, 1.0)
		var step := Vector3(_stance(which), up, 0.0) * share
		ankles[i] = (ankles[i] as Vector3) + step
		legs[i] = (legs[i] as Vector3) + down
		knees[i] = (knees[i] as Vector3) + (down + step) * 0.5
	joints.ankles = ankles
	joints.knees = knees
	joints.legs = legs
