# One swing's trail. While the swing is live it remembers where the blade was
# and draws a smooth ribbon through those places.
extends RefCounted

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Spec := preload("res://view/effects/spec.gd")
const Behind := preload("res://view/effects/behind.gd")

const SHADER := preload("res://view/effects/shaders/trail.gdshader")
const KEPT: int = 48
## Seconds of blade history the ribbon shows.
const SPAN: float = 0.1
const FADE: float = 0.14
## How solid the ribbon is with reduced flash: at full, a long sweep straight
## after a hit counted as one flash more.
const CALM_SOLID: float = 0.3
## Once a blow is struck the ribbon is eaten from its old end, starting this long
## after contact and gone by the next, longer behind a heavy blow.
const EAT_FROM: float = 1.0 / 60.0
const EATEN_BY: float = 7.0 / 60.0
const HEAVY_EATEN_BY: float = 9.0 / 60.0

var node: MeshInstance3D
var active: bool = false
var who: int = -1
var _material: ShaderMaterial
var _inner_from: Node3D
var _outer_from: Node3D
## True when this swing follows a weapon and not an arc of its own.
var _on_blade: bool = false
## True once the swing was cut short: the ribbon takes no further place.
var _done: bool = false
## Seconds since the freeze of a contact took hold, below 0 before one.
var _struck: float = -1.0
var _heavy: bool = false
var _times := PackedFloat32Array()
var _inner := PackedVector3Array()
var _outer := PackedVector3Array()
var _shown_inner := PackedVector3Array()
var _shown_outer := PackedVector3Array()
var _count: int = 0
var _age: float = 0.0
var _live: float = 0.0
# Without an attached blade the swing is an arc worked out from the event.
var _centre: Vector3
var _forward: Vector3
var _reach: float = 1.3


func _init() -> void:
	node = Meshes.node(Meshes.trail(), SHADER, 3)
	_material = node.material_override as ShaderMaterial
	_material.set_shader_parameter("noise", Textures.noise())
	_times.resize(KEPT)
	_inner.resize(KEPT)
	_outer.resize(KEPT)
	_shown_inner.resize(Meshes.TRAIL_POINTS)
	_shown_outer.resize(Meshes.TRAIL_POINTS)


## From a blow on, the attacker's ribbon is drawn behind the one struck. With
## calm, a second heavy blow in one flight leaves none: it would be one change more.
static func set_behind(trails: Array, attacker: int, s: Spec, heavy: bool = true,
		calm: bool = false) -> void:
	for trail: RefCounted in trails:
		if trail.active and trail.who == attacker and calm and heavy and s.again:
			trail.stop()
		elif trail.active and trail.who == attacker:
			trail._heavy = heavy
			var body: Vector3 = Behind.body(s)
			(trail.node.material_override as ShaderMaterial).set_shader_parameter("behind",
					Vector4(body.x, body.y, body.z, 1.0))


## blade holds the inner and outer marker, or is empty.
func start(owner_index: int, blade: Array, centre: Vector3, forward: Vector3, live: float,
		style: int, color: Color, power: float, seed_value: float) -> void:
	who = owner_index
	_on_blade = blade.size() == 2
	_inner_from = blade[0] if _on_blade and is_instance_valid(blade[0]) else null
	_outer_from = blade[1] if _on_blade and is_instance_valid(blade[1]) else null
	_centre = centre
	_forward = forward
	_live = clampf(live, 0.03, 1.5)
	_age = 0.0
	_count = 0
	_done = false
	_struck = -1.0
	_heavy = false
	_material.set_shader_parameter("eaten", 0.0)
	active = true
	node.visible = false
	_material.set_shader_parameter("behind", Vector4.ZERO)
	_material.set_shader_parameter("style", style)
	_material.set_shader_parameter("color", color)
	_material.set_shader_parameter("power", power)
	_material.set_shader_parameter("seed", seed_value)
	if _blade_gone():
		stop()
		return
	_sample()


## Adds where the weapon was before the swing was reported, newest first, each as
## [seconds before now, inner, outer].
func seed_past(past: Array) -> void:
	# Once: more than the first sample means it has its past already.
	if not active or _count > 1:
		return
	for entry: Array in past:
		if _count >= KEPT:
			break
		_times[_count] = -float(entry[0])
		_inner[_count] = entry[1]
		_outer[_count] = entry[2]
		_count += 1


## No more samples: what is there fades away.
func finish() -> void:
	_live = minf(_live, _age)
	_done = true


## In a hit's freeze the ribbon keeps its place and is eaten away. One just begun
## takes the pose the hit froze, so that there is something to show.
func hold(delta: float = 1.0 / 60.0) -> void:
	if not active or _blade_gone():
		return
	if _age <= 0.0:
		_age = 0.001
		# A swing stopped as it began still shows, in the freeze, what it remembers.
		if not _done:
			_sample()
		_draw(0.0, false)
	_eat(0.0 if _struck < 0.0 else delta)


func _eat(delta: float) -> void:
	_struck = maxf(_struck, 0.0) + delta
	var by: float = HEAVY_EATEN_BY if _heavy else EATEN_BY
	var eaten: float = clampf((_struck - EAT_FROM) / (by - EAT_FROM), 0.0, 1.0)
	# Above 0 from the contact on: the blade's end is broken up at once.
	_material.set_shader_parameter("eaten", maxf(eaten, 0.001))
	if eaten >= 1.0:
		stop()


## A weapon that was freed or taken out of the scene has nothing left to follow.
func _blade_gone() -> bool:
	return _on_blade and not (is_instance_valid(_inner_from) and is_instance_valid(_outer_from)
			and _placed(_inner_from) and _placed(_outer_from))


## Whether a marker is in the scene. Tests, which have no scene, answer for it.
func _placed(marker: Node3D) -> bool:
	return marker.is_inside_tree()


func _place(marker: Node3D) -> Vector3:
	return marker.global_position


## Turns a trail already on screen down; it never turns one up.
func calm(power: float) -> void:
	var now: Variant = _material.get_shader_parameter("power")
	if active and now != null:
		_material.set_shader_parameter("power", minf(now, power))


## True until it is first advanced.
func fresh() -> bool:
	return _age == 0.0


func stop() -> void:
	active = false
	node.visible = false


func _sample() -> void:
	var near: Vector3
	var far: Vector3
	if _on_blade:
		near = _place(_inner_from)
		far = _place(_outer_from)
	else:
		var turn: float = lerpf(2.1, -0.7, clampf(_age / _live, 0.0, 1.0))
		var out: Vector3 = _forward * cos(turn) + Vector3.UP * sin(turn)
		near = _centre + out * _reach * 0.3
		far = _centre + out * _reach
	for i: int in range(mini(_count, KEPT - 1), 0, -1):
		_times[i] = _times[i - 1]
		_inner[i] = _inner[i - 1]
		_outer[i] = _outer[i - 1]
	_times[0] = _age
	_inner[0] = near
	_outer[0] = far
	_count = mini(_count + 1, KEPT)


func advance(delta: float) -> void:
	if not active:
		return
	if _blade_gone():
		stop()
		return
	if _struck >= 0.0:
		_eat(delta)
		if not active:
			return
	var before_end: bool = _age < _live
	_age += delta
	# A slow frame may jump past the end: take the last sample there, and show
	# the ribbon for this frame however late it is.
	var crossed: bool = before_end and _age > _live + 0.0001
	if crossed:
		var now: float = _age
		_age = _live
		_sample()
		_age = now
	elif _age <= _live + 0.0001:
		_sample()
	var after: float = maxf(_age - _live, 0.0)
	if crossed:
		after = minf(after, FADE * 0.5)
	if after >= FADE:
		stop()
		return
	_draw(after, crossed)


## The ribbon from what is remembered; after is how long past the live time.
func _draw(after: float, crossed: bool) -> void:
	if _count < 2:
		return
	# Newest first. After the live ticks the old end keeps catching up.
	var newest: float = _times[0]
	var oldest: float = maxf(_times[_count - 1], (newest if crossed else _age) - SPAN)
	oldest = minf(oldest, newest - 0.001)
	var at: int = 0
	for i: int in Meshes.TRAIL_POINTS:
		var time: float = lerpf(newest, oldest, float(i) / (Meshes.TRAIL_POINTS - 1))
		while at < _count - 2 and _times[at + 1] > time:
			at += 1
		var t: float = clampf((_times[at] - time) / maxf(_times[at] - _times[at + 1], 0.0001), 0.0, 1.0)
		var before: int = maxi(at - 1, 0)
		var last: int = mini(at + 2, _count - 1)
		_shown_inner[i] = _inner[at].cubic_interpolate(_inner[at + 1], _inner[before], _inner[last], t)
		_shown_outer[i] = _outer[at].cubic_interpolate(_outer[at + 1], _outer[before], _outer[last], t)
	_material.set_shader_parameter("inner", _shown_inner)
	_material.set_shader_parameter("outer", _shown_outer)
	# A turned-down power is what reduced flash gives a ribbon.
	var power: Variant = _material.get_shader_parameter("power")
	var solid: float = 1.0 if power == null or float(power) >= 1.0 else CALM_SOLID
	# Two values: the end thins by the one, and reduced flash is faint by the other.
	_material.set_shader_parameter("fade", 1.0 - after / FADE)
	_material.set_shader_parameter("solid", solid)
	node.visible = true
