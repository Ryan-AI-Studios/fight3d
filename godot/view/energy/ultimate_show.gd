# The light of an Ultimate's scene: colour draining away, the seven cuts, and
# the click at which they open. Drawn from how far the scene has got.
extends Node3D

const Scene := preload("res://view/energy/ultimate_scene.gd")
const Effects := preload("res://view/effects/effects.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Flat := preload("res://view/energy/flat.gd")
const Burst := preload("res://view/energy/burst.gd")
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

## Each cut's two layers, built once and only stretched after that.
var _glows: Array[Flat] = []
var _cores: Array[Flat] = []
var _burst := Burst.new()
var _playing: bool = false
var _clicked: bool = false


func _init() -> void:
	for layer: Array[Flat] in [_glows, _cores]:
		for i: int in CUTS:
			var cut := Flat.new()
			cut.torn(Vector3.ZERO, Vector3.RIGHT, 1.0, 1.0, Vector3.BACK, i)
			cut.flush()
			cut.visible = false
			# The white lies over the colour, whichever cut is nearer.
			cut.material_override.render_priority = 5 if is_same(layer, _cores) else 4
			layer.append(cut)
			add_child(cut)
	add_child(_burst)


func draw(state: Dictionary, rules: Dictionary, blend: float, effects: Effects) -> void:
	var who: int = Scene.striker(state)
	if who < 0:
		if _playing:
			clear()
			effects.screen.hold_drain(0.0, Color.WHITE)
			effects.screen.lift()
		return
	var color: Color = Contacts.color(who, state, rules)
	var t: float = Scene.time(state, rules, blend)
	var total: float = Scene.move_of(state, rules).scene
	if not _playing:
		_playing = true
		effects.screen.darken(Color(0.0, 0.0, 0.01), 0.7)
		effects.stop_trails()
	effects.screen.hold_drain(minf(t / DRAIN, clampf((total - t) / RETURN, 0.0, 1.0)), color)
	var spots: Array[Vector3] = Scene.places(state, rules)
	var way: Vector3 = Scene.way_of(spots)
	var height: float = float(rules.fighters[state.fighters[1 - who].who].height) / Units.METER
	var chest: Vector3 = spots[1] + Vector3.UP * height * 0.66
	if t >= Scene.LINES:
		_cuts(t, chest, way, color, effects.reduced_flash)
	else:
		_hide_cuts()
	_burst.show_at(chest, t - Scene.CLICK, color, effects.reduced_flash)
	if t >= Scene.CLICK and not _clicked:
		_clicked = true
		# Its drifting and its light would be a change of their own.
		if not effects.reduced_flash:
			_dust(who, Contacts.style(who, state, rules), chest, way, color, effects)


# Thin and still until the click, then opening in one wave and only fading.
func _cuts(t: float, chest: Vector3, way: Vector3, color: Color, calm: bool) -> void:
	var since: float = t - Scene.CLICK
	var after: bool = since >= 0.0
	var opened: float = clampf(since / OPEN, 0.0, 1.0)
	var left: float = 1.0 - smoothstep(0.2, 1.0, opened)
	var grown: float = clampf((t - Scene.LINES) / 3.0, 0.0, 1.0)
	# The wave: wide at once when not reduced, slower when it is.
	var wave: float = smoothstep(0.0, Burst.RISE[int(calm)], since) if after else 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	var facing: Vector3 = camera.global_basis.z if camera != null else Vector3.BACK
	var glare: float = 0.8 if calm else 1.0
	# Reduced, they stay thin: light over a small part of the screen is no flash.
	var thick: float = 0.0 if calm else wave
	var glow := Color(color.r * 1.7, color.g * 1.7, color.b * 1.9,
			lerpf(0.45, 0.85, wave) * left * glare)
	var core: Color = Color(1.0, 1.0, 1.0) * lerpf(1.1, 1.4, wave) * glare
	core.a = left * 0.95
	for i: int in CUTS:
		var angle: float = deg_to_rad(LINES[i][0])
		var along: Vector3 = way * cos(angle) + Vector3.UP * sin(angle)
		var middle: Vector3 = chest + Vector3.UP * float(LINES[i][1]) + facing * (0.3 + 0.012 * i)
		# Never nothing at all: a transform cannot be flat.
		var half: float = maxf(lerpf(0.85, 1.25, wave) * grown, 0.001)
		_glows[i].color = glow
		_glows[i].place(_stretch(middle, along * half, lerpf(0.035, 0.23, thick), facing))
		_cores[i].color = core
		_cores[i].place(_stretch(middle, along * half * 0.92, lerpf(0.012, 0.11, thick), facing))


# A cut built one long each way and one wide, laid along reach.
static func _stretch(middle: Vector3, reach: Vector3, width: float, facing: Vector3) -> Transform3D:
	return Transform3D(Basis(reach, -reach.cross(facing).normalized() * width, facing), middle)


func _hide_cuts() -> void:
	for cut: Flat in _glows + _cores:
		cut.visible = false


# Dull dust thrown up under the one cut, and a light on the fighters that fades.
func _dust(who: int, style: int, chest: Vector3, way: Vector3, color: Color,
		effects: Effects) -> void:
	effects.play({"kind": "knockdown", "who": who, "position": chest, "direction": way,
			"strength": 1.0, "color": color, "style": style})
	effects.layers.flare(chest, color, 1.2 if effects.reduced_flash else 2.5, 0.6)


func clear() -> void:
	_playing = false
	_clicked = false
	_burst.visible = false
	_hide_cuts()
