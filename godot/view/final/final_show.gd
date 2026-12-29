# What the Final Stroke adds to a match's view: the ring round the beaten fighter
# and the dimming while it is offered, and the dust of one let pass. Each
# fighter's scene has its own node, by looks.gd. What came of the offer is
# after.gd's; the short fades count ticks.
extends Node3D

const Scene := preload("res://view/final/final_scene.gd")
const Looks := preload("res://view/final/looks.gd")
const After := preload("res://view/final/after.gd")
const Daze := preload("res://view/final/daze.gd")
const Ring := preload("res://view/final/ring.gd")
const Effects := preload("res://view/effects/effects.gd")
const Fx := preload("res://sim/fx.gd")
const Units := preload("res://view/units.gd")
const TEAR := preload("res://view/final/tear.gdshader")

## Ticks to dim as the offer opens and to lift again once it is let pass.
const DIM_IN: float = 20.0
const DIM_OUT: float = 20.0
const DIM: float = 0.45
## How much of the paper's white reduced flash keeps.
const CALM_WHITE: float = 0.55
## A scene calms the court from its first tick, or walking over it counts as
## flashes: over how many ticks, and how far, all the way with reduced flash.
const CALM_IN: float = 20.0
const CALM: float = 0.75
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
## Fighter's name to the node that draws its scene.
var _shows: Dictionary = {}
var _values: Dictionary = {}
var _offered_at: int = -1
## How far the dimming had come when the offer was last drawn.
var _dimmed: float = 0.0
var _dusted: bool = false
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
	for name: String in Looks.TABLE:
		var show: Node3D = (Looks.TABLE[name].show as GDScript).new()
		_shows[name] = show
		# Taken up by a show that draws on it, and by no other.
		show.set("picture", _material)
		add_child(show)
	add_child(ring)


## Once each drawn frame, after the bodies and the camera. view is the match view.
func draw(view: Node3D, state: Dictionary, blend: float) -> void:
	if _warming:
		return
	var rules: Dictionary = view.rules()
	var tick: int = state.tick
	if after.became == "":
		_forget()
	_values = {"dim": 0.0, "cut": 0.0, "open": 0.0, "spread": 0.0, "cover": 0.0, "frozen": 0.0}
	_floor_calm = 0.0
	ring.visible = false
	if after.became == After.OFFERED:
		_offered_at = tick if _offered_at < 0 else _offered_at
		_dimmed = clampf((tick - _offered_at + blend) / DIM_IN, 0.0, 1.0)
		_offer(view, state, _dimmed, 1.0)
	elif after.became == After.FELL:
		var since: float = tick - after.ended + blend
		if since < DIM_OUT:
			_offer(view, state, _dimmed, clampf(1.0 - since / DIM_OUT, 0.0, 1.0))
		if since >= Daze.LANDS and not _dusted:
			_dust(state)
	if after.became == After.STRUCK and Scene.playing(state):
		var far: float = 1.0 if effects != null and effects.reduced_flash else CALM
		_floor_calm = smoothstep(0.0, CALM_IN, Scene.time(state, rules, blend)) * far
	var white: float = CALM_WHITE if effects != null and effects.reduced_flash else 1.0
	_material.set_shader_parameter("white", white)
	var since: float = -1.0 if after.ended < 0 else tick - after.ended + blend
	for name: String in _shows:
		var mine: bool = after.became == After.STRUCK \
				and name == str(rules.fighters[state.fighters[after.winner].who].name)
		_shows[name].draw(view, state, blend, mine, since, white, _values)
		# Under its own picture a scene may have the floor bare in either mode.
		if _shows[name].get("bare") == true:
			_floor_calm = 1.0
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
	var size: Vector2 = get_viewport().get_visible_rect().size.max(Vector2.ONE)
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
	for name: String in _shows:
		_shows[name].warm(at)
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
			break
	_warming = false
	_hide()


func clear() -> void:
	after.clear()
	_forget()
	_warming = false
	_hide()


func _forget() -> void:
	_offered_at = -1
	_dimmed = 0.0
	_dusted = false
	for name: String in _shows:
		_shows[name].clear()


func _hide() -> void:
	_picture.visible = false
	for name: String in _shows:
		_shows[name].rest()
	ring.visible = false
