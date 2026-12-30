# The full-picture pass and the camera shake. Both are calmer, or gone, with the
# reduced-flash setting.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const FlashBudget := preload("res://view/effects/flash_budget.gd")

const SHADER := preload("res://view/effects/shaders/screen.gdshader")
const RIPPLE_LIFE: float = 0.26
const FLASH_LIFE: float = 0.09
const DRAIN_IN: float = 0.22
const DRAIN_OUT: float = 0.45
## Seconds an Ultimate's dimming takes to come, and how deep it goes.
const DIM_IN: float = 0.3
const DIM_DEPTH: float = 0.35
const DIM_REDUCED: float = 0.15
const Parts := preload("res://view/stage/parts.gd")

var reduced: bool = false
var ripple_allowed: bool = true
var budget := FlashBudget.new()
var drain: float = 0.0
## True while someone sets the drain himself.
var held: bool = false
var _node: MeshInstance3D
var _material: ShaderMaterial
var _draining: bool = false
var _ripple_age: float = RIPPLE_LIFE
var _ripple_power: float = 0.0
var _ripple_at: Vector3
var _flash_age: float = FLASH_LIFE
var _flash_peak: float = 0.0
var _shake: float = 0.0
var _clock: float = 0.0
var _dark: bool = false
## How far the dimming has come, 0 to 1, and the drain it has seen.
var _dim: float = 0.0
var _drained: float = 0.0
## Set once the color starts to return, so that a tick drawn twice does not
## darken again.
var _returning: bool = false
## Just asked for and not yet drawn: it does not age before its first frame.
var _new_ripple: bool = false
var _new_flash: bool = false


func _init() -> void:
	_node = Meshes.node(Meshes.screen_quad(), SHADER, -20)
	_material = _node.material_override as ShaderMaterial
	add_child(_node)


func ripple(at: Vector3, power: float) -> void:
	if reduced or not ripple_allowed:
		return
	_ripple_at = at
	_ripple_age = 0.0
	_ripple_power = power
	_new_ripple = true


## A single tinted frame over the whole picture, if the budget allows it.
func flash(color: Color, strength: float) -> void:
	if reduced or not budget.take(_clock):
		return
	_flash_age = 0.0
	_flash_peak = strength
	_new_flash = true
	_material.set_shader_parameter("flash_color", color)


## The start of an Ultimate: the picture dims while its color drains, and comes
## back with it. With the part switched off, the single dark frame it was.
func darken(color: Color, strength: float) -> void:
	if not Parts.dim:
		flash(color, strength)
		return
	_dark = true
	_drained = 0.0
	_returning = false


## Ends the dimming, however far the Ultimate got.
func lift() -> void:
	_dark = false


func dimmed() -> float:
	return _dim * (DIM_REDUCED if reduced else DIM_DEPTH)


func shake(amount: float) -> void:
	if not reduced:
		_shake = maxf(_shake, amount)


## Ends a flash, ripple or shake that is already under way, at once: time may
## be stopped, with nothing coming to redraw the picture.
func calm() -> void:
	_flash_age = FLASH_LIFE
	_ripple_age = RIPPLE_LIFE
	_shake = 0.0
	_material.set_shader_parameter("flash", 0.0)
	_material.set_shader_parameter("ripple_power", 0.0)
	_node.visible = drain > 0.0 or _dim > 0.0


## True for a point the camera cannot see because it is behind it. There its
## place on the screen is meaningless.
static func behind(view: Transform3D, at: Vector3) -> bool:
	return view.basis.z.dot(at - view.origin) >= 0.0


## Meters to move the camera by this frame, across and up.
func shake_offset() -> Vector2:
	return Vector2(sin(_clock * 83.0), cos(_clock * 67.0)) * _shake * Parts.shake


func set_drain(on: bool, keep: Color) -> void:
	_draining = on
	held = false
	if not on:
		lift()
	if on:
		_material.set_shader_parameter("keep", keep)


## Sets the drain outright, for a scene that keeps its own time.
func hold_drain(amount: float, keep: Color) -> void:
	_draining = amount > 0.0
	held = amount > 0.0
	drain = amount
	if amount > 0.0:
		_material.set_shader_parameter("keep", keep)


func clear() -> void:
	held = false
	_draining = false
	drain = 0.0
	_ripple_age = RIPPLE_LIFE
	_flash_age = FLASH_LIFE
	_shake = 0.0
	_dark = false
	_dim = 0.0
	_node.visible = false


func advance(delta: float, camera: Camera3D) -> void:
	_clock += delta
	if not (_draining and drain > 0.0 and held):
		drain = move_toward(drain, 1.0 if _draining else 0.0, delta / (DRAIN_IN if _draining else DRAIN_OUT))
	_ripple_age = minf(_ripple_age + (0.0 if _new_ripple else delta), RIPPLE_LIFE)
	_flash_age = minf(_flash_age + (0.0 if _new_flash else delta), FLASH_LIFE)
	_new_ripple = false
	_new_flash = false
	_shake = maxf(_shake - delta * 0.5, 0.0) * exp(-delta * 9.0)
	var rippling: bool = _ripple_age < RIPPLE_LIFE
	if camera != null and camera.is_inside_tree() and behind(camera.global_transform, _ripple_at):
		rippling = false
	var flashing: bool = _flash_age < FLASH_LIFE
	# It goes as the color comes back, and not before the color has gone.
	_returning = _returning or drain < _drained
	if drain <= 0.0 and _drained > 0.0:
		_dark = false
	_drained = drain
	_dim = move_toward(_dim, 1.0 if _dark and not _returning else 0.0, delta / DIM_IN)
	_node.visible = rippling or flashing or drain > 0.0 or _dim > 0.0
	if not _node.visible:
		return
	if rippling and camera != null and camera.is_inside_tree():
		var size: Vector2 = camera.get_viewport().get_visible_rect().size
		if size.x > 0.0 and size.y > 0.0:
			_material.set_shader_parameter("centre", camera.unproject_position(_ripple_at) / size)
	_material.set_shader_parameter("ripple_age", _ripple_age / RIPPLE_LIFE)
	_material.set_shader_parameter("ripple_power", _ripple_power if rippling else 0.0)
	_material.set_shader_parameter("drain", drain)
	_material.set_shader_parameter("dim", dimmed())
	var left: float = 1.0 - _flash_age / FLASH_LIFE
	_material.set_shader_parameter("flash", _flash_peak * left if flashing else 0.0)
