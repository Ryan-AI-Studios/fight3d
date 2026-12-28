# What the Final Stroke adds to a match's view: the daze, the ring round the
# beaten fighter and the dimming while it is offered, and in its scene the cut,
# the tear, the ink and what he stands before. Read from the state alone, but for
# the short fades, which count ticks.
extends Node3D

const Scene := preload("res://view/final/final_scene.gd")
const Daze := preload("res://view/final/daze.gd")
const Rounds := preload("res://sim/rounds.gd")
const Fx := preload("res://sim/fx.gd")
const Units := preload("res://view/units.gd")
const TEAR := preload("res://view/final/tear.gdshader")
const BACKDROP := preload("res://view/final/backdrop.gdshader")

## Ticks to dim as the offer opens, and to clear the ink after the scene.
const DIM_IN: float = 20.0
const CLEAR: float = 24.0
const DIM: float = 0.45
const TAPE := Vector2(16.0, 9.0)

## Per player: a person plays it, and so is shown the ring.
var human: Array[bool] = [true, true]
var _daze := Daze.new()
var _layer := CanvasLayer.new()
var _picture := ColorRect.new()
var _material := ShaderMaterial.new()
var _backdrop := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _ring_paint := StandardMaterial3D.new()
var _offered_at: int = -1
var _last_scene: int = -1
var _ended_at: int = -1


func _init() -> void:
	# Over the fight and under its text.
	_layer.layer = 0
	_material.shader = TEAR
	_picture.material = _material
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.visible = false
	_layer.add_child(_picture)
	add_child(_layer)
	var quad := QuadMesh.new()
	quad.size = TAPE
	var paint := ShaderMaterial.new()
	paint.shader = BACKDROP
	paint.set_shader_parameter("size", TAPE)
	_backdrop.mesh = quad
	_backdrop.material_override = paint
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_backdrop.visible = false
	add_child(_backdrop)
	_ring_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = _ring_paint
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)


func daze(shape: Dictionary, state: Dictionary, rules: Dictionary, i: int) -> void:
	_daze.lay(shape, state, rules, i)


## Once each drawn frame, after the bodies and the camera. view is the match view.
func draw(view: Node3D, state: Dictionary, blend: float) -> void:
	var rules: Dictionary = view.rules()
	var tick: int = state.tick
	var offered: bool = state.phase == Rounds.FINISH and int(state.scene_left) == 0 \
			and int(state.final_left) > 0
	var playing: bool = Scene.playing(state)
	_offered_at = -1 if not offered else (tick if _offered_at < 0 else _offered_at)
	var values: Dictionary = {"dim": 0.0, "cut": 0.0, "open": 0.0, "spread": 0.0, "cover": 0.0}
	_ring.visible = false
	_backdrop.visible = false
	if offered:
		values.dim = DIM * clampf((tick - _offered_at + blend) / DIM_IN, 0.0, 1.0)
		_show_ring(state, rules)
		var camera: Camera3D = view.camera()
		var size: Vector2 = get_viewport().get_visible_rect().size
		for i: int in 2:
			var chest: Vector3 = view.body(i).position + Vector3.UP * 0.9
			values[["one", "two"][i]] = camera.unproject_position(chest) / size
	if playing:
		var t: float = Scene.time(state, rules, blend)
		_last_scene = tick
		values.cut = smoothstep(float(Scene.CUT_FROM) + 6.0, float(Scene.CUT_TO), t) * 1.02
		if t < float(Scene.TURN):
			values.open = 0.035 * smoothstep(float(Scene.TEAR), float(Scene.INK) + 10.0, t)
			values.spread = smoothstep(float(Scene.INK), float(Scene.TURN), t)
			values.cover = smoothstep(float(Scene.TURN) - 10.0, float(Scene.TURN), t)
		else:
			values.cut = 0.0
			values.cover = 1.0 - smoothstep(float(Scene.TURN), float(Scene.TURN) + 16.0, t)
			_show_backdrop(view, state, rules)
	# Over, or skipped: the ink clears rather than vanishing.
	if not playing and _last_scene >= 0:
		_ended_at = _last_scene
		_last_scene = -1
	if not playing and _ended_at >= 0:
		values.cover = 1.0 - smoothstep(0.0, CLEAR, tick - _ended_at + blend)
		if values.cover <= 0.0 or tick < _ended_at:
			_ended_at = -1
	_picture.visible = values.dim > 0.0 or values.cut > 0.0 or values.open > 0.0 \
			or values.cover > 0.0
	for name: String in values:
		_material.set_shader_parameter(name, values[name])


func _show_ring(state: Dictionary, rules: Dictionary) -> void:
	var by: int = state.final_by
	if not human[by]:
		return
	var winner: Dictionary = state.fighters[by]
	var loser: Dictionary = state.fighters[1 - by]
	var reach: float = float(rules.combat.final_reach) / Units.METER
	if _ring.mesh == null:
		var torus := TorusMesh.new()
		torus.inner_radius = reach - 0.025
		torus.outer_radius = reach + 0.025
		torus.rings = 96
		_ring.mesh = torus
	_ring.position = Units.point(loser.x, 0, loser.z) + Vector3.UP * 0.01
	# The same whole-number distance the rules measure.
	var dx: int = int(loser.x) - int(winner.x)
	var dz: int = int(loser.z) - int(winner.z)
	var near: bool = Fx.isqrt(dx * dx + dz * dz) <= int(rules.combat.final_reach)
	_ring_paint.albedo_color = Color(0.9, 0.92, 1.0, 0.85 if near else 0.25)
	_ring.visible = true


func _show_backdrop(view: Node3D, state: Dictionary, rules: Dictionary) -> void:
	var camera: Camera3D = view.camera()
	var spots: Dictionary = Scene.places(state, rules, camera.position)
	var side: Vector3 = spots.side
	_backdrop.position = (spots.winner as Vector3) - side * Scene.BEHIND + Vector3.UP * 1.5
	_backdrop.basis = Basis.looking_at(-side, Vector3.UP)
	_backdrop.visible = true


func clear() -> void:
	_daze = Daze.new()
	_offered_at = -1
	_last_scene = -1
	_ended_at = -1
	_picture.visible = false
	_backdrop.visible = false
	_ring.visible = false
