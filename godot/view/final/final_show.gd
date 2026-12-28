# What the Final Stroke adds to a match's view: the ring round the beaten fighter
# and the dimming while it is offered, in its scene the cut, the tear, the ink and
# what he stands before, and the dust of one let pass. What came of the offer is
# after.gd's; the short fades count ticks.
extends Node3D

const Scene := preload("res://view/final/final_scene.gd")
const After := preload("res://view/final/after.gd")
const Daze := preload("res://view/final/daze.gd")
const Ring := preload("res://view/final/ring.gd")
const Effects := preload("res://view/effects/effects.gd")
const Fx := preload("res://sim/fx.gd")
const Units := preload("res://view/units.gd")
const TEAR := preload("res://view/final/tear.gdshader")
const BACKDROP := preload("res://view/final/backdrop.gdshader")

## Ticks to dim as the offer opens, to lift again once it is let pass, to close
## the ink over the scene's last picture, and to clear it.
const DIM_IN: float = 20.0
const DIM_OUT: float = 20.0
const CLOSE: float = 15.0
const CLEAR: float = 24.0
const DIM: float = 0.45
## How much of the paper's white reduced flash keeps.
const CALM_WHITE: float = 0.55
## The scene calms the court from its first tick, or his walk over it counts as
## flashes: over how many ticks, and how far, all the way with reduced flash.
const CALM_IN: float = 20.0
const CALM: float = 0.75
const TAPE := Vector2(16.0, 9.0)
const WARM_FRAMES: int = 6

## Per player: a person plays it, and so is shown the ring.
var human: Array[bool] = [true, true]
## Where the dust of the fall is played, or null.
var effects: Effects
var after := After.new()
var ring := Ring.new()
var _layer := CanvasLayer.new()
var _picture := ColorRect.new()
var _material := ShaderMaterial.new()
var _backdrop := MeshInstance3D.new()
var _values: Dictionary = {}
var _offered_at: int = -1
var _was_playing: bool = false
var _closing_from: int = -1
var _dusted: bool = false
var _backed: bool = false
var _warming: bool = false
var _floor_calm: float = 0.0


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
	add_child(ring)


## Once each drawn frame, after the bodies and the camera. view is the match view.
func draw(view: Node3D, state: Dictionary, blend: float) -> void:
	if _warming:
		return
	var rules: Dictionary = view.rules()
	var tick: int = state.tick
	var playing: bool = Scene.playing(state)
	if after.became == "":
		_offered_at = -1
		_closing_from = -1
		_was_playing = false
		_dusted = false
		_backed = false
	_values = {"dim": 0.0, "cut": 0.0, "open": 0.0, "spread": 0.0, "cover": 0.0, "frozen": 0.0}
	_floor_calm = 0.0
	_backdrop.visible = false
	ring.visible = false
	if after.became == After.OFFERED:
		_offered_at = tick if _offered_at < 0 else _offered_at
		_offer(view, state, clampf((tick - _offered_at + blend) / DIM_IN, 0.0, 1.0), 1.0)
	elif after.became == After.FELL:
		var since: float = tick - after.ended + blend
		if since < DIM_OUT:
			_offer(view, state, 1.0, 1.0 - since / DIM_OUT)
		if since >= Daze.LANDS and not _dusted:
			_dust(state)
	if playing:
		_scene(view, state, Scene.time(state, rules, blend))
	elif _was_playing:
		# Over or skipped: the last picture is kept for the ink to close over.
		_closing_from = after.ended
		_keep_picture()
	_was_playing = playing
	if _closing_from >= 0:
		var gone: float = tick - _closing_from + blend
		_values.frozen = 1.0 if gone < CLOSE else 0.0
		_values.cover = clampf(gone / CLOSE, 0.0, 1.0) if gone < CLOSE \
				else 1.0 - smoothstep(0.0, CLEAR, gone - CLOSE)
		if gone >= CLOSE + CLEAR:
			_closing_from = -1
	var white: float = CALM_WHITE if effects != null and effects.reduced_flash else 1.0
	_material.set_shader_parameter("white", white)
	(_backdrop.material_override as ShaderMaterial).set_shader_parameter("white", white)
	_picture.visible = _values.dim > 0.0 or _values.cut > 0.0 or _values.open > 0.0 \
			or _values.cover > 0.0 or _values.frozen > 0.0
	for name: String in _values:
		_material.set_shader_parameter(name, _values[name])


## How far the court is brought back to bare stone, 0 to 1.
func floor_calm() -> float:
	return _floor_calm


## A value the picture was last drawn with.
func shown(name: String) -> float:
	return float(_values.get(name, 0.0))


# How dark the offer makes all round the two, apart from the arena's own light.
func _dimming(dimmed: float, fade: float) -> float:
	return DIM * dimmed * fade


# The dimming and the ring, both at fade of their strength.
func _offer(view: Node3D, state: Dictionary, dimmed: float, fade: float) -> void:
	_values.dim = _dimming(dimmed, fade)
	var camera: Camera3D = view.camera()
	var size: Vector2 = get_viewport().get_visible_rect().size
	for i: int in 2:
		var chest: Vector3 = view.body(i).position + Vector3.UP * 0.9
		_material.set_shader_parameter(["one", "two"][i], camera.unproject_position(chest) / size)
	var by: int = after.winner
	if not human[by]:
		return
	var winner: Dictionary = state.fighters[by]
	var loser: Dictionary = state.fighters[1 - by]
	var reach: int = view.rules().combat.final_reach
	# The same whole-number distance the rules measure.
	var dx: int = int(loser.x) - int(winner.x)
	var dz: int = int(loser.z) - int(winner.z)
	ring.lay(Units.point(loser.x, 0, loser.z), float(reach) / Units.METER,
			Fx.isqrt(dx * dx + dz * dz) <= reach, fade)


func _scene(view: Node3D, state: Dictionary, t: float) -> void:
	var far: float = 1.0 if effects != null and effects.reduced_flash else CALM
	_floor_calm = smoothstep(0.0, CALM_IN, t) * far
	_values.cut = smoothstep(float(Scene.CUT_FROM) + 6.0, float(Scene.CUT_TO), t) * 1.02
	if t < float(Scene.TURN):
		_values.open = smoothstep(float(Scene.TEAR), float(Scene.INK), t)
		# Fast out of the gap and slower at the end.
		var poured: float = clampf((t - Scene.INK) / float(Scene.TURN - 5 - Scene.INK), 0.0, 1.0)
		_values.spread = 1.0 - pow(1.0 - poured, 1.4)
		_values.cover = smoothstep(float(Scene.TURN) - 10.0, float(Scene.TURN), t)
		return
	_values.cut = 0.0
	_values.cover = 1.0 - smoothstep(float(Scene.TURN), float(Scene.TURN) + 14.0, t)
	var spots: Dictionary = Scene.places(state, view.rules())
	var side: Vector3 = spots.side
	_backdrop.position = -side * Scene.BEHIND + Vector3.UP * 1.5
	# He has been moved under the ink: hair and coat must not swing from it.
	var model: Node3D = view.model(Scene.striker(state))
	if not _backed and model != null:
		_backed = true
		model.get("cloth").call("reset")
	_backdrop.basis = Basis.looking_at(-side, Vector3.UP)
	_backdrop.visible = true
	# Under the torn paper the floor is bare in either mode.
	_floor_calm = 1.0


func _keep_picture() -> void:
	if DisplayServer.get_name() != "headless":
		var image: Image = get_viewport().get_texture().get_image()
		_material.set_shader_parameter("still", ImageTexture.create_from_image(image))


func _dust(state: Dictionary) -> void:
	_dusted = true
	if effects != null:
		var fallen: Dictionary = state.fighters[1 - after.winner]
		effects.play({"kind": "knockdown", "position": Units.point(fallen.x, 0, fallen.z),
				"who": after.winner})


## Draws all of it once, behind the cover the match loads under, so that the
## blow which opens an offer does not stop to build a shader.
func warm_up(at: Vector3) -> void:
	_warming = true
	_backdrop.position = at
	_backdrop.visible = true
	ring.lay(Vector3(at.x, 0.0, at.z), 1.0, true, 1.0)
	_picture.visible = true
	var steps: Array = [{"dim": 0.4}, {"cut": 0.5}, {"open": 0.6, "spread": 0.5}]
	for frame: int in WARM_FRAMES:
		var step: Dictionary = {"dim": 0.0, "cut": 0.0, "open": 0.0, "spread": 0.0, "cover": 0.0,
				"frozen": 0.0}
		step.merge(steps[frame % steps.size()], true)
		for name: String in step:
			_material.set_shader_parameter(name, step[name])
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_warming = false
	_picture.visible = false
	_backdrop.visible = false
	ring.visible = false


func clear() -> void:
	after.clear()
	_offered_at = -1
	_closing_from = -1
	_was_playing = false
	_picture.visible = false
	_backdrop.visible = false
	ring.visible = false
