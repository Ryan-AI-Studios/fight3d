# One shared side-on camera that follows the view angle and keeps both in frame.
extends Camera3D

const Units := preload("res://view/units.gd")

const FIELD_OF_VIEW: float = 35.0
const NEAREST: float = 6.5
## Room kept beside the fighters, in meters.
const MARGIN: float = 2.6


func _init() -> void:
	fov = FIELD_OF_VIEW
	current = true


## view is the angle of screen right, in simulation steps.
func frame(first: Vector3, second: Vector3, view: float) -> void:
	var angle: float = Units.radians(view)
	var into_screen := Vector3(sin(angle), 0.0, -cos(angle))
	var size: Vector2 = get_viewport().get_visible_rect().size
	var half_width: float = tan(deg_to_rad(fov) * 0.5) * size.x / size.y
	var apart: float = Vector2(first.x - second.x, first.z - second.z).length()
	var distance: float = maxf(NEAREST, (apart + MARGIN) * 0.5 / half_width)
	var target: Vector3 = (first + second) * 0.5
	target.y = 0.95 + maxf(first.y, second.y) * 0.3
	position = target - into_screen * distance + Vector3.UP * (distance * 0.2)
	look_at(target)
