# One shared side-on camera that follows the view angle and keeps both in frame.
extends Camera3D

const Units := preload("res://view/units.gd")

const FIELD_OF_VIEW: float = 35.0
const NEAREST: float = 6.5
## Room kept beside the fighters, in meters.
const MARGIN: float = 2.6
## How far a head stands above the height a fighter is framed by, in meters.
const CROWN: float = 1.8
## Share of the picture's height kept clear above the highest head, when the
## bottom of it is covered.
const HEADROOM: float = 0.02

## The camera follows along the floor at once, but rises only as far as the
## highest head needs: an ordinary jump leaves it where it stands, so that the
## whole picture does not slide up and down, which counts as flashing. It comes
## back down by this share of what is left in one tick.
const DOWN_PACE: float = 0.06
## The highest in the picture a head may come before the camera rises, from -1
## at the bottom to 1 at the top.
const TOP: float = 0.85
## Meters in one tick that only a new placing moves anyone.
const JUMPED: float = 2.0
## Ticks of the past kept, for a match gone back.
const KEPT: int = 120

## Share of the picture's height, from the bottom, that something lies over. The
## floor under the fighters is kept above it. None, and nothing is changed.
var covered: float = 0.0
## How much higher than the heights framed by the highest head may be: one up on
## a staff is framed by only half the climb.
var above: float = 0.0
# The rise held, by the match's tick: [rise, positions].
var _held: Dictionary = {}
var _tick: int = -1
var _scene: bool = false
var _phase: String = ""


func _init() -> void:
	fov = FIELD_OF_VIEW
	current = true


## Takes a tick of the match, which moves the rise held. By ticks alone, so
## that it moves alike however often it is drawn. A tick seen before and
## unchanged is only drawn again; one gone back to starts over from the tick
## before it.
func follow(state: Dictionary) -> void:
	var tick: int = state.tick
	var first: Vector3 = Units.point(state.fighters[0].x, state.fighters[0].y, state.fighters[0].z)
	var second: Vector3 = Units.point(state.fighters[1].x, state.fighters[1].y, state.fighters[1].z)
	var at: Array = [first, second]
	if _held.has(tick) and (_held[tick][1] as Array) == at:
		return
	var last: Array = _held.get(tick - 1, [])
	# A round's start, a scene's end and fighters put somewhere else are no
	# movement to ease after.
	var placed: bool = last.is_empty() or _scene or (state.phase == "opening" and _phase != "opening") \
			or (last[1][0] as Vector3).distance_to(first) > JUMPED \
			or (last[1][1] as Vector3).distance_to(second) > JUMPED
	_scene = int(state.scene_left) > 0
	_phase = state.phase
	var size: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var needed: float = _needed(maxf(first.y, second.y),
			_distance(Vector2(first.x - second.x, first.z - second.z).length(), size))
	var rise: float = needed
	if not placed:
		# Nothing eases while a blow holds the fighters still.
		rise = last[0] if int(state.freeze) > 0 else lerpf(last[0], 0.0, DOWN_PACE)
		rise = maxf(rise, needed)
	_held[tick] = [rise, at]
	_tick = tick
	for old: int in _held.keys():
		if old < tick - KEPT or old > tick:
			_held.erase(old)


# How far back the camera stands for two this far apart across the floor.
func _distance(apart: float, size: Vector2) -> float:
	var half_width: float = tan(deg_to_rad(fov) * 0.5) * size.x / maxf(size.y, 1.0)
	return maxf(NEAREST, (apart + MARGIN) * 0.5 / half_width)


# How far the camera must rise for the highest head to stay under TOP.
func _needed(high: float, distance: float) -> float:
	var room: float = TOP * tan(deg_to_rad(fov) * 0.5) * distance
	return maxf(0.0, high + above + CROWN - 0.95 - room)


## view is the angle of screen right, in simulation steps. time is the match's
## tick as drawn, between two ticks. With no tick taken, the camera is placed.
func frame(first: Vector3, second: Vector3, view: float, higher: float = 0.0,
		time: float = 0.0) -> void:
	above = higher
	var size: Vector2 = get_viewport().get_visible_rect().size
	if _tick < 0:
		place(first, second, view, size)
		return
	var from: Array = _held.get(floori(time), _held[_tick])
	var to: Array = _held.get(floori(time) + 1, from)
	var held: float = lerpf(from[0], to[0], time - floorf(time))
	var needed: float = _needed(maxf(first.y, second.y),
			_distance(Vector2(first.x - second.x, first.z - second.z).length(), size))
	# Never so high that it loses feet which a fresh framing would keep: with one
	# of the two high up and the other on the floor, it is framed as afresh.
	var distance: float = _distance(Vector2(first.x - second.x, first.z - second.z).length(), size)
	var floor_room: float = tan(deg_to_rad(fov) * 0.5) * distance * TOP - 0.95
	var most: float = maxf(maxf(first.y, second.y) * 0.5, minf(first.y, second.y) + floor_room)
	_frame(first, second, view, size, minf(maxf(held, needed), most))


## size is the window's. A minimized window has none, and then nothing moves.
## Frames the two afresh, halfway up with whoever is off the floor.
func place(first: Vector3, second: Vector3, view: float, size: Vector2) -> void:
	_frame(first, second, view, size, maxf(first.y, second.y) * 0.5)


func _frame(first: Vector3, second: Vector3, view: float, size: Vector2, rise: float) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var angle: float = Units.radians(view)
	var into_screen := Vector3(sin(angle), 0.0, -cos(angle))
	var distance: float = _distance(Vector2(first.x - second.x, first.z - second.z).length(), size)
	var target: Vector3 = (first + second) * 0.5
	target.y = 0.95 + rise
	_aim(into_screen, target, distance)
	if covered > 0.0:
		_clear(first, second, into_screen, target, distance)


func _aim(into_screen: Vector3, target: Vector3, distance: float) -> void:
	position = target - into_screen * distance + Vector3.UP * (distance * 0.2)
	look_at(target)


# Lowers the camera until the floor stands above what covers the picture, and
# draws it back where the highest head would then leave at the top.
func _clear(first: Vector3, second: Vector3, into_screen: Vector3, target: Vector3,
		distance: float) -> void:
	var middle := Vector3(target.x, 0.0, target.z)
	var crown: Vector3 = middle + Vector3.UP * (maxf(first.y, second.y) + above + CROWN)
	# As heights in the picture, from -1 at the bottom to 1 at the top.
	var floor_at: float = covered * 2.0 - 1.0
	var limit: float = 1.0 - HEADROOM * 2.0
	# Drawing back moves both, so it is gone over again until it settles.
	for pass_of: int in 4:
		_aim(into_screen, target, distance)
		var up: Vector3 = basis.inverse() * Vector3.UP
		var slope: float = tan(deg_to_rad(fov) * 0.5)
		var feet: Vector3 = transform.affine_inverse() * middle
		var drop: float = maxf(0.0, (floor_at * slope * -feet.z - feet.y) / (up.y + floor_at * slope * up.z))
		position.y -= drop
		var head: Vector3 = transform.affine_inverse() * crown
		var high: float = head.y / (-head.z * slope)
		if high <= limit:
			return
		distance *= (high - floor_at) / (limit - floor_at)
