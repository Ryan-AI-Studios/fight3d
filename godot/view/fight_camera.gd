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

## Share of the picture's height, from the bottom, that something lies over. The
## floor under the fighters is kept above it. None, and nothing is changed.
var covered: float = 0.0
## How much higher than the heights framed by the highest head may be: one up on
## a staff is framed by only half the climb.
var above: float = 0.0


func _init() -> void:
	fov = FIELD_OF_VIEW
	current = true


## view is the angle of screen right, in simulation steps.
func frame(first: Vector3, second: Vector3, view: float, higher: float = 0.0) -> void:
	above = higher
	place(first, second, view, get_viewport().get_visible_rect().size)


## size is the window's. A minimized window has none, and then nothing moves.
func place(first: Vector3, second: Vector3, view: float, size: Vector2) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var angle: float = Units.radians(view)
	var into_screen := Vector3(sin(angle), 0.0, -cos(angle))
	var half_width: float = tan(deg_to_rad(fov) * 0.5) * size.x / size.y
	var apart: float = Vector2(first.x - second.x, first.z - second.z).length()
	var distance: float = maxf(NEAREST, (apart + MARGIN) * 0.5 / half_width)
	var target: Vector3 = (first + second) * 0.5
	target.y = 0.95 + maxf(first.y, second.y) * 0.5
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
