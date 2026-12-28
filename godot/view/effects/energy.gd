# The things that last: projectiles, the beam with its charge-up, a lone
# charge-up and the auras. A small fixed set of each.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Spec := preload("res://view/effects/spec.gd")

const ORB := preload("res://view/effects/shaders/orb.gdshader")
const BEAM := preload("res://view/effects/shaders/beam.gdshader")
const AURA := preload("res://view/effects/shaders/aura.gdshader")
const PROJECTILES: int = 4
const FIGHTERS: int = 2
const BEAM_CHARGE: float = 0.55

## Called with the beam's start and its spec on the tick it fires.
var on_fire: Callable
var _orbs: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _auras: Array[Dictionary] = []
var _clock: float = 0.0


func _init() -> void:
	for i: int in PROJECTILES:
		_orbs.append(_slot(ORB, Meshes.quad(), 1))
	for i: int in FIGHTERS:
		var beam: Dictionary = _slot(BEAM, Meshes.strip(), 1)
		beam.muzzle = _slot(ORB, Meshes.quad(), 2)
		beam.head = _slot(ORB, Meshes.quad(), 2)
		_beams.append(beam)
		_auras.append(_slot(AURA, Meshes.quad(), -2))


func _slot(shader: Shader, mesh: Mesh, priority: int) -> Dictionary:
	var node: MeshInstance3D = Meshes.node(mesh, shader, priority)
	var material := node.material_override as ShaderMaterial
	material.set_shader_parameter("noise", Textures.noise())
	add_child(node)
	return {"node": node, "material": material, "active": false, "age": 0.0, "life": 0.0}


func _set_values(slot: Dictionary, values: Dictionary) -> void:
	var material: ShaderMaterial = slot.material
	for key: String in values:
		material.set_shader_parameter(key, values[key])


## Called every frame, so it takes single values and builds nothing.
func _param(slot: Dictionary, key: StringName, value: Variant) -> void:
	(slot.material as ShaderMaterial).set_shader_parameter(key, value)


func _show(slot: Dictionary, on: bool) -> void:
	(slot.node as MeshInstance3D).visible = on


func _look(s: Spec, power: float) -> Dictionary:
	return {"color": s.color, "style": s.style, "power": power, "strength": 1.0}


func projectile(s: Spec, power: float) -> void:
	var slot: Dictionary = _free(_orbs)
	slot.active = true
	slot.age = 0.0
	slot.life = s.duration if s.duration > 0.0 else 1.6
	slot.velocity = s.direction * s.speed
	var size: float = lerpf(1.1, 1.7, s.strength)
	var values: Dictionary = _look(s, power)
	values.merge({"size": Vector2.ONE * size, "stream": 1.0, "gather": 0.0, "seed": float(s.who) + 0.3,
			"turn": 0.0})
	_set_values(slot, values)
	(slot.node as Node3D).position = s.at
	_show(slot, true)


func _free(pool: Array[Dictionary]) -> Dictionary:
	var oldest: Dictionary = pool[0]
	for slot: Dictionary in pool:
		if not slot.active:
			return slot
		if slot.age > oldest.age:
			oldest = slot
	return oldest


## Screen angle of each flying projectile, kept up to date by the owner.
func aim_projectiles(camera: Camera3D) -> void:
	for slot: Dictionary in _orbs:
		if slot.active:
			var toward: Vector3 = camera.global_basis.inverse() * (slot.velocity as Vector3)
			_param(slot, &"turn", atan2(toward.y, toward.x))


## charge alone when fire is false; otherwise the charge leads into the beam.
func beam(s: Spec, power: float, fire: bool) -> void:
	var slot: Dictionary = _beams[posmod(s.who, FIGHTERS)]
	slot.active = true
	slot.age = 0.0
	slot.fire = fire
	slot.spec = s
	slot.charge = BEAM_CHARGE if fire else (s.duration if s.duration > 0.0 else 0.8)
	slot.life = slot.charge + ((s.duration if s.duration > 0.0 else 0.6) if fire else 0.12)
	slot.fired = false
	_set_values(slot, _look(s, power))
	for part: Dictionary in [slot.muzzle, slot.head]:
		var values: Dictionary = _look(s, power)
		values.merge({"stream": 0.0, "gather": 0.0, "seed": 1.7, "turn": 0.0})
		_set_values(part, values)
	(slot.muzzle.node as Node3D).position = s.at
	_show(slot, false)
	_show(slot.head, false)


func aura(s: Spec, power: float) -> void:
	var slot: Dictionary = _auras[posmod(s.who, FIGHTERS)]
	slot.active = true
	slot.age = 0.0
	slot.life = s.duration if s.duration > 0.0 else INF
	slot.ending = false
	_set_values(slot, _look(s, power))
	_set_values(slot, {"strength": 0.0, "size": Vector2(2.0, 2.5)})
	move_aura(s.who, s.at)
	_show(slot, true)


## The aura follows its fighter. at is the point between the feet.
func move_aura(who: int, at: Vector3) -> void:
	(_auras[posmod(who, FIGHTERS)].node as Node3D).position = at + Vector3(0.0, 1.18, 0.0)


func end_aura(who: int) -> void:
	var slot: Dictionary = _auras[posmod(who, FIGHTERS)]
	if slot.active:
		slot.life = minf(float(slot.life), float(slot.age) + 0.3)


func advance(delta: float) -> void:
	_clock = fposmod(_clock + delta, 1000.0)
	for slot: Dictionary in _orbs:
		if _tick(slot, delta):
			var node: Node3D = slot.node
			node.position += (slot.velocity as Vector3) * delta
			var left: float = float(slot.life) - float(slot.age)
			_param(slot, &"clock", _clock)
			_param(slot, &"strength", clampf(left / 0.12, 0.0, 1.0))
	for slot: Dictionary in _auras:
		if _tick(slot, delta):
			var into: float = clampf(float(slot.age) / 0.14, 0.0, 1.0)
			var out: float = clampf((float(slot.life) - float(slot.age)) / 0.3, 0.0, 1.0)
			_param(slot, &"clock", _clock)
			_param(slot, &"strength", into * out)
	for slot: Dictionary in _beams:
		if _tick(slot, delta):
			_advance_beam(slot)
		else:
			_show(slot.muzzle, false)
			_show(slot.head, false)


func _tick(slot: Dictionary, delta: float) -> bool:
	if not slot.active:
		return false
	slot.age += delta
	if slot.age >= slot.life:
		slot.active = false
		_show(slot, false)
		return false
	return true


func _advance_beam(slot: Dictionary) -> void:
	var s: Spec = slot.spec
	var age: float = slot.age
	var charge: float = slot.charge
	_show(slot.muzzle, true)
	if age < charge or not slot.fire:
		# Charging: streaks fall into a ball that swells and then tightens.
		var t: float = clampf(age / charge, 0.0, 1.0)
		var size: float = 0.35 + 1.25 * t - 0.45 * smoothstep(0.82, 1.0, t)
		_param(slot.muzzle, &"clock", _clock)
		_param(slot.muzzle, &"size", Vector2.ONE * size * 1.5)
		_param(slot.muzzle, &"gather", 1.0 - t * 0.4)
		_param(slot.muzzle, &"strength", clampf(t * 4.0, 0.0, 1.0))
		return
	if not slot.fired:
		slot.fired = true
		if on_fire.is_valid():
			on_fire.call(s)
	var since: float = age - charge
	var left: float = float(slot.life) - age
	var reach: float = s.length * (1.0 - pow(1.0 - clampf(since / 0.07, 0.0, 1.0), 2.0))
	# A fat first instant, then a steady shaft that thins away at the end.
	var width: float = (0.3 + 0.24 * exp(-since * 16.0)) * clampf(left / 0.16, 0.0, 1.0)
	width *= lerpf(0.75, 1.2, s.strength)
	var end: Vector3 = s.at + s.direction * reach
	_param(slot, &"from_point", s.at)
	_param(slot, &"to_point", end)
	_param(slot, &"width", width)
	_param(slot, &"clock", _clock)
	_show(slot, true)
	_param(slot.muzzle, &"clock", _clock)
	_param(slot.muzzle, &"size", Vector2.ONE * width * 3.0)
	_param(slot.muzzle, &"gather", 0.0)
	_param(slot.muzzle, &"strength", 1.0)
	(slot.head.node as Node3D).position = end
	_param(slot.head, &"clock", _clock + 3.1)
	_param(slot.head, &"size", Vector2.ONE * width * 2.4)
	_param(slot.head, &"strength", clampf(left / 0.16, 0.0, 1.0))
	_show(slot.head, true)


func clear() -> void:
	var everything: Array[Dictionary] = []
	everything.append_array(_orbs)
	everything.append_array(_auras)
	for slot: Dictionary in _beams:
		everything.append(slot)
		_show(slot.muzzle, false)
		_show(slot.head, false)
	for slot: Dictionary in everything:
		slot.active = false
		_show(slot, false)
