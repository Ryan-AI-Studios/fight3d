# The light of an Ultimate's scene: colour draining away, the seven cuts, and
# the click at which they open. Drawn from how far the scene has got.
extends Node3D

const Scene := preload("res://view/energy/ultimate_scene.gd")
const Effects := preload("res://view/effects/effects.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Flat := preload("res://view/energy/flat.gd")
const Units := preload("res://view/units.gd")

const CUTS: int = 7
## Each cut's angle from level, in degrees, and its height over the chest, in meters.
const LINES: Array = [[8.0, 0.0], [62.0, 0.1], [-38.0, -0.12], [118.0, -0.05], [-6.0, 0.28],
		[34.0, -0.3], [-70.0, 0.05]]
## Ticks of colour draining at the start and coming back at the end.
const DRAIN: float = 30.0
const RETURN: float = 18.0
## Ticks the opened cuts take to fade.
const OPEN: float = 40.0

var _glow := Flat.new()
var _core := Flat.new()
var _playing: bool = false
var _clicked: bool = false


func _init() -> void:
	add_child(_glow)
	add_child(_core)


func draw(state: Dictionary, rules: Dictionary, blend: float, effects: Effects) -> void:
	var who: int = Scene.striker(state)
	if who < 0:
		if _playing:
			clear()
			effects.screen.hold_drain(0.0, Color.WHITE)
		return
	var color: Color = Contacts.color(who, state, rules)
	var t: float = Scene.time(state, rules, blend)
	var total: float = Scene.move_of(state, rules).scene
	if not _playing:
		_playing = true
		effects.screen.flash(Color(0.0, 0.0, 0.01), 0.7)
		effects.stop_trails()
	effects.screen.hold_drain(minf(t / DRAIN, clampf((total - t) / RETURN, 0.0, 1.0)), color)
	var spots: Array[Vector3] = Scene.places(state, rules)
	var way: Vector3 = (spots[1] - spots[0]).normalized()
	var height: float = float(rules.fighters[state.fighters[1 - who].who].height) / Units.METER
	var chest: Vector3 = spots[1] + Vector3.UP * height * 0.66
	if t >= Scene.LINES:
		_cuts(t, chest, way, color, effects.reduced_flash)
	_glow.flush()
	_core.flush()
	if t >= Scene.CLICK and not _clicked:
		_clicked = true
		_burst(who, Contacts.style(who, state, rules), chest, way, color, effects)


# Thin and still until the click, then wide, bright and gone.
func _cuts(t: float, chest: Vector3, way: Vector3, color: Color, calm: bool) -> void:
	var opened: float = clampf((t - Scene.CLICK) / OPEN, 0.0, 1.0)
	var after: bool = t >= Scene.CLICK
	var left: float = 1.0 - smoothstep(0.35, 1.0, opened)
	var grown: float = clampf((t - Scene.LINES) / 3.0, 0.0, 1.0)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var facing: Vector3 = camera.global_basis.z if camera != null else Vector3.BACK
	var glare: float = 0.55 if calm else 1.0
	_glow.color = Color(color.r * 1.7, color.g * 1.7, color.b * 1.9, (0.9 if after else 0.45) * left * glare)
	_core.color = Color(1.0, 1.0, 1.0) * (1.5 if after else 1.1) * glare
	_core.color.a = left * 0.95
	for i: int in CUTS:
		var angle: float = deg_to_rad(LINES[i][0])
		var along: Vector3 = way * cos(angle) + Vector3.UP * sin(angle)
		var middle: Vector3 = chest + Vector3.UP * float(LINES[i][1]) + facing * (0.3 + 0.012 * i)
		var half: float = (1.25 if after else 0.85) * grown
		var flare: float = 1.0 - smoothstep(0.0, 0.25, opened) if after else 0.0
		_glow.stroke(middle - along * half, middle + along * half,
				(0.1 + 0.16 * flare) if after else 0.035, facing)
		_core.stroke(middle - along * half * 0.92, middle + along * half * 0.92,
				(0.03 + 0.06 * flare) if after else 0.012, facing)


# The largest effect of the scene, on the click.
func _burst(who: int, style: int, chest: Vector3, way: Vector3, color: Color,
		effects: Effects) -> void:
	var event: Dictionary = {"kind": "counter", "who": who, "position": chest, "direction": way,
			"strength": 1.0, "color": color, "style": style, "target": Vector3(chest.x, 0.0, chest.z)}
	effects.play(event)
	for kind: String in ["launch", "knockdown"]:
		var more: Dictionary = event.duplicate()
		more.kind = kind
		effects.play(more)
	effects.layers.flare(chest, color, 5.0, 0.5)


func clear() -> void:
	_playing = false
	_clicked = false
	_glow.flush()
	_core.flush()
