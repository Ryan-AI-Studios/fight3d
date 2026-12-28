# The beam and its charge-up, one per fighter. The hot core is as wide as what
# hits; the sheath, floor light and muzzle give it weight. A beam shows at full
# width for its live time and only then thins away.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Spec := preload("res://view/effects/spec.gd")

const ORB := preload("res://view/effects/shaders/orb.gdshader")
const BEAM := preload("res://view/effects/shaders/beam.gdshader")
const FLOOR := preload("res://view/effects/shaders/beam_floor.gdshader")
const FIGHTERS: int = 2
const CHARGE: float = 0.55
## Seconds of thinning after the live time is over.
const TAIL: float = 0.16
## Seconds the first, fattest instant takes to settle.
const PUNCH: float = 0.09


class Beam:
	var body: MeshInstance3D
	var ground: MeshInstance3D
	var muzzle: MeshInstance3D
	var head: MeshInstance3D
	var spec: Spec
	var active: bool = false
	var fire: bool = false
	var fired: bool = false
	var age: float = 0.0
	var charge: float = 0.0
	var live: float = 0.0


## Called with the beam's spec on the tick it fires.
var on_fire: Callable
## Reduced flash: no fat white first instant and no jump of light on the floor.
var calm: bool = false
## Set for a beam whose width players judge: no narrow throat at its source,
## dim outside its core, and no balls of light or fat first instant.
var true_width: bool = false
var _beams: Array[Beam] = []
var _clock: float = 0.0


func _init() -> void:
	for i: int in FIGHTERS:
		var beam := Beam.new()
		beam.body = _part(BEAM, Meshes.strip(), 1)
		beam.ground = _part(FLOOR, Meshes.strip(), -6)
		beam.muzzle = _part(ORB, Meshes.quad(), 2)
		beam.head = _part(ORB, Meshes.quad(), 2)
		_beams.append(beam)


func _part(shader: Shader, mesh: Mesh, priority: int) -> MeshInstance3D:
	var node: MeshInstance3D = Meshes.node(mesh, shader, priority)
	(node.material_override as ShaderMaterial).set_shader_parameter("noise", Textures.noise())
	add_child(node)
	return node


func _param(node: MeshInstance3D, key: StringName, value: Variant) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter(key, value)


func _hide(beam: Beam) -> void:
	for node: MeshInstance3D in [beam.body, beam.ground, beam.muzzle, beam.head]:
		node.visible = false


## A charge alone when fire is false; otherwise the charge leads into the beam.
func start(s: Spec, power: float, fire: bool, windup: float = CHARGE) -> void:
	var beam: Beam = _beams[posmod(s.who, FIGHTERS)]
	_hide(beam)
	beam.spec = s
	beam.active = true
	beam.fire = fire
	beam.fired = false
	beam.age = 0.0
	beam.charge = windup if fire else (s.duration if s.duration > 0.0 else 0.8)
	_param(beam.body, &"throat", 0.08 if true_width else 0.55)
	_param(beam.body, &"opening", 0.35 if true_width else 0.8)
	_param(beam.body, &"sheath", 0.55 if true_width else 1.0)
	_param(beam.body, &"outside", 0.4 if true_width else 1.0)
	beam.live = (s.duration if s.duration > 0.0 else 0.6) if fire else 0.0
	for node: MeshInstance3D in [beam.body, beam.ground, beam.muzzle, beam.head]:
		_param(node, &"color", s.color)
		_param(node, &"power", power)
		_param(node, &"style", s.style)
	for node: MeshInstance3D in [beam.muzzle, beam.head]:
		_param(node, &"stream", 0.0)
		_param(node, &"gather", 0.0)
		_param(node, &"seed", 1.7)
		_param(node, &"turn", 0.0)
	beam.muzzle.position = s.at


## Applies the reduced-flash setting to beams already playing.
func set_calm(on: bool, power: float) -> void:
	calm = on
	for beam: Beam in _beams:
		if not beam.active:
			continue
		for node: MeshInstance3D in [beam.body, beam.ground, beam.muzzle, beam.head]:
			_param(node, &"power", power)
		if beam.fired:
			_firing(beam)


func advance(delta: float) -> void:
	_clock = fposmod(_clock + delta, 1000.0)
	for beam: Beam in _beams:
		if not beam.active:
			continue
		beam.age += delta
		_draw(beam)


## Draws a started beam as it is a number of seconds after its start, for one who
## keeps the time itself and never calls advance().
func pose(who: int, age: float, length: float) -> void:
	var beam: Beam = _beams[posmod(who, FIGHTERS)]
	_clock = age
	beam.age = age
	beam.spec.length = length
	_hide(beam)
	beam.active = true
	_draw(beam)


## Takes one fighter's beam and charge away.
func stop(who: int) -> void:
	var beam: Beam = _beams[posmod(who, FIGHTERS)]
	beam.active = false
	_hide(beam)


func _draw(beam: Beam) -> void:
	var end: float = beam.charge + (beam.live + TAIL if beam.fire else 0.12)
	if beam.age >= end:
		beam.active = false
		_hide(beam)
	elif beam.age < beam.charge or not beam.fire:
		_charging(beam)
	else:
		_firing(beam)


## Streaks fall into a ball that swells all the way to the shot.
func _charging(beam: Beam) -> void:
	var t: float = clampf(beam.age / beam.charge, 0.0, 1.0)
	var size: float = 0.25 + 0.95 * t
	beam.muzzle.visible = true
	_param(beam.muzzle, &"clock", _clock)
	_param(beam.muzzle, &"size", Vector2.ONE * size * 1.5)
	_param(beam.muzzle, &"gather", 1.0 - t * 0.4)
	_param(beam.muzzle, &"strength", clampf(t * 4.0, 0.0, 1.0))


func _firing(beam: Beam) -> void:
	var s: Spec = beam.spec
	var first: bool = not beam.fired
	beam.fired = true
	var since: float = beam.age - beam.charge
	var thinning: float = clampf((since - beam.live) / TAIL, 0.0, 1.0)
	var punch: float = 0.0 if calm or true_width else 1.0 - clampf(since / PUNCH, 0.0, 1.0)
	# Nearly the whole length on the first frame, all of it three frames later.
	var reach: float = s.length * (0.55 + 0.45 * clampf(since / 0.045, 0.0, 1.0))
	var tip: Vector3 = s.at + s.direction * reach
	var half: float = s.width * 0.5
	for node: MeshInstance3D in [beam.body, beam.ground]:
		_param(node, &"from_point", s.at)
		_param(node, &"to_point", tip)
		_param(node, &"clock", _clock)
		node.visible = true
	_param(beam.body, &"half_width", half * (1.0 - thinning * 0.5))
	_param(beam.body, &"punch", punch)
	_param(beam.body, &"body_left", 1.0 - thinning)
	_param(beam.body, &"strength", 1.0 - smoothstep(0.5, 1.0, thinning))
	_param(beam.ground, &"strength", (1.0 + punch) * (1.0 - thinning))
	for node: MeshInstance3D in [beam.muzzle, beam.head]:
		_param(node, &"clock", _clock + (0.0 if node == beam.muzzle else 3.1))
		_param(node, &"gather", 0.0)
		_param(node, &"strength", 1.0 - thinning)
		node.visible = not true_width
	_param(beam.muzzle, &"size", Vector2.ONE * half * (15.0 + 9.0 * punch) * (1.0 - thinning * 0.6))
	beam.head.position = tip
	_param(beam.head, &"size", Vector2.ONE * half * 11.0 * (1.0 - thinning * 0.5))
	# Last, so that a listener may clear or restart this very beam.
	if first and on_fire.is_valid():
		on_fire.call(s)


func clear() -> void:
	for beam: Beam in _beams:
		beam.active = false
		_hide(beam)
