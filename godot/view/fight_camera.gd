# One shared side-on camera that follows the view angle and keeps both in frame.
extends Camera3D

const Units := preload("res://view/units.gd")

const FIELD_OF_VIEW: float = 35.0
const NEAREST: float = 6.5
## Room kept beside the fighters, in meters.
const MARGIN: float = 2.6
## A jump higher than this, in meters, moves the camera back this much for each
## meter more, so that the jumper stays below the health bars.
const HIGH: float = 1.1
const BACK: float = 2.0

## The height the jump in use reaches, in meters. Up to HIGH the camera stays put.
var jumps_to: float = 0.0


func _init() -> void:
	fov = FIELD_OF_VIEW
	current = true


## view is the angle of screen right, in simulation steps.
func frame(first: Vector3, second: Vector3, view: float) -> void:
	place(first, second, view, get_viewport().get_visible_rect().size)


## size is the window's. A minimized window has none, and then nothing moves.
func place(first: Vector3, second: Vector3, view: float, size: Vector2) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var angle: float = Units.radians(view)
	var into_screen := Vector3(sin(angle), 0.0, -cos(angle))
	var half_width: float = tan(deg_to_rad(fov) * 0.5) * size.x / size.y
	var apart: float = Vector2(first.x - second.x, first.z - second.z).length()
	var rise: float = maxf(first.y, second.y)
	var distance: float = maxf(NEAREST, (apart + MARGIN) * 0.5 / half_width)
	# Far enough back that a high jumper and the floor are both in the picture.
	if jumps_to > HIGH:
		distance = maxf(distance, NEAREST + maxf(rise - HIGH, 0.0) * BACK)
	var target: Vector3 = (first + second) * 0.5
	target.y = 0.95 + rise * 0.5
	position = target - into_screen * distance + Vector3.UP * (distance * 0.2)
	look_at(target)
