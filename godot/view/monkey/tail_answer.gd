# What his body does to the tail. Starting, stopping, turning, dropping and
# rising leave it behind: a spring is pulled by how fast he goes, swings past
# once and settles, and each place along the tail takes it a little later than
# the one before. It steps on the view's tick, so it stands still in a freeze.
extends RefCounted

const Gait := preload("res://view/gait.gd")

## The spring's turn in radians a tick, and how much of it dies away.
const STIFF: float = 0.31
const DAMP: float = 0.3
## Radians of rise per meter a tick going forward and going up, and of swing per
## meter a tick going sideways and per radian a tick of turning.
const AHEAD: float = 6.0
const UP: float = 5.0
const SIDE: float = 4.0
const TURN: float = 3.0
## Radians a tick of shove per meter a tick the speed changes by: it carries on
## as it was going when he sets off, stops and lands.
const JOLT: float = 3.0
## A slow sway of the hips, as when he bounces where he stands, counts for this
## much of its speed, and all of it from GENTLE to FIRM meters a tick: it ripples
## the tail and never whips it.
const CALM: float = 0.3
const GENTLE: float = 0.015
const FIRM: float = 0.04
## No speed counts for more than this many meters a tick.
const FASTEST: float = 0.12
const FURTHEST: float = 0.55
## And no further down than this, where his legs and the staff are.
const LOWEST: float = 0.25
## Ticks the tip is behind the root.
const LATE: float = 6.0
## The sway in step with his hips, in radians.
const SWAY := Vector2(0.06, 0.1)

var _value := Vector2.ZERO
var _speed := Vector2.ZERO
var _place := Vector3.INF
## His speed forward, sideways and up, in meters a tick.
var _moving := Vector3.ZERO
var _facing: float = 0.0
var _time: float = -INF
## Steps taken, for the beat, and how much of the beat shows.
var _steps: float = 0.0
var _going: float = 0.0
## The last few ticks of the spring, oldest first.
var _when: PackedFloat32Array = []
var _what: PackedVector2Array = []


func reset() -> void:
	_value = Vector2.ZERO
	_speed = Vector2.ZERO
	_place = Vector3.INF
	_moving = Vector3.ZERO
	_time = -INF
	_steps = 0.0
	_going = 0.0
	_when = []
	_what = []


## How fast he goes forward, in meters a tick: below nothing going backward.
func forward() -> float:
	return _moving.x


## Where his step is, -1 to 1, and nothing when he takes none.
func beat() -> float:
	return sin(TAU * _steps) * _going


## A shove, in radians a tick.
func kick(push: Vector2) -> void:
	_speed += push


## body is where the fighter is drawn and hips where they are on him.
func see(fighter: Dictionary, clock: float, body: Transform3D, hips: Vector3) -> void:
	var place: Vector3 = body * hips
	var ahead: Vector3 = body.basis.x.normalized()
	var facing: float = atan2(ahead.z, ahead.x)
	var ticks: float = clock - _time
	# Anew after a gap, and after being put somewhere else.
	if _place == Vector3.INF or ticks < 0.0 or ticks > 12.0 or place.distance_to(_place) > 1.0:
		reset()
	elif ticks > 0.0001:
		var moved: Vector3 = (place - _place) / ticks
		moved *= lerpf(CALM, 1.0, smoothstep(GENTLE, FIRM, moved.length()))
		var forward: float = clampf(moved.dot(ahead), -FASTEST, FASTEST)
		var aside: float = clampf(moved.dot(body.basis.z.normalized()), -FASTEST, FASTEST)
		var rising: float = clampf(moved.y, -FASTEST, FASTEST)
		var pull := Vector2(-AHEAD * maxf(forward, 0.0) - 0.5 * AHEAD * minf(forward, 0.0)
				- UP * rising, -SIDE * aside + TURN * angle_difference(_facing, facing) / ticks)
		var now := Vector3(forward, aside, rising)
		var change: Vector3 = now - _moving
		_moving = now
		_speed -= Vector2(change.x + change.z, change.y) * JOLT
		var parts: int = ceili(ticks)
		var step: float = ticks / parts
		for i: int in parts:
			_speed += (STIFF * STIFF * (pull - _value) - 2.0 * DAMP * STIFF * _speed) * step
			_value = (_value + _speed * step).limit_length(FURTHEST)
			_value.x = maxf(_value.x, -LOWEST)
		var flat: float = Vector2(moved.x, moved.z).length()
		var walking: bool = fighter.attack == "" and int(fighter.y) == 0 \
				and fighter.action in ["step", "dash", "run"] and flat > 0.005
		_going = move_toward(_going, 1.0 if walking else 0.0, ticks / 8.0)
		if walking:
			# As many steps as his legs take at that speed: gait.gd.
			_steps += (Gait.CADENCE + Gait.CADENCE_PER_SPEED * flat * 60.0) * ticks / 60.0
	_place = place
	_facing = facing
	_time = clock
	while _when.size() > 1 and _when[1] <= clock - LATE:
		_when.remove_at(0)
		_what.remove_at(0)
	_when.append(clock)
	_what.append(_value)


## The rise and swing it gives at this far along, root 0 and tip 1.
func at(along: float) -> Vector2:
	if _when.is_empty():
		return Vector2.ZERO
	var then: float = _time - along * LATE
	var k: int = _when.size() - 1
	while k > 0 and _when[k - 1] >= then:
		k -= 1
	var value: Vector2 = _what[k]
	if k > 0 and _when[k] > then:
		value = _what[k - 1].lerp(value, inverse_lerp(_when[k - 1], _when[k], then))
	var beat: float = TAU * (_steps - 0.3 * along)
	return value + Vector2(SWAY.x * sin(beat), SWAY.y * sin(beat * 0.5)) * along * _going
