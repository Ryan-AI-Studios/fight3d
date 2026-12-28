# The other things that last: projectiles and auras. A small fixed set of each.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Spec := preload("res://view/effects/spec.gd")

const ORB := preload("res://view/effects/shaders/orb.gdshader")
const AURA := preload("res://view/effects/shaders/aura.gdshader")
const PROJECTILES: int = 4
const FIGHTERS: int = 2

var _orbs: Array[Dictionary] = []
var _auras: Array[Dictionary] = []
var _clock: float = 0.0


func _init() -> void:
	for i: int in PROJECTILES:
		_orbs.append(_slot(ORB, Meshes.quad(), 1))
	for i: int in FIGHTERS:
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


## turn is the screen angle it leaves at.
func projectile(s: Spec, power: float, turn: float = 0.0) -> void:
	var slot: Dictionary = _free(_orbs)
	slot.active = true
	slot.age = 0.0
	slot.life = s.duration if s.duration > 0.0 else 1.6
	slot.velocity = s.direction * s.speed
	var size: float = lerpf(1.1, 1.7, s.strength)
	var values: Dictionary = _look(s, power)
	values.merge({"size": Vector2.ONE * size, "stream": 1.0, "gather": 0.0, "seed": float(s.who) + 0.3,
			"turn": turn})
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
			var turn: float = screen_turn(camera.global_basis, slot.velocity)
			if not is_nan(turn):
				_param(slot, &"turn", turn)


## The screen angle of a velocity, or NAN when it runs too nearly along the
## camera's line to have one, so the last angle should stay.
static func screen_turn(view: Basis, velocity: Vector3) -> float:
	var toward: Vector3 = view.inverse() * velocity
	var flat: float = Vector2(toward.x, toward.y).length()
	return atan2(toward.y, toward.x) if flat > 0.001 and flat > 0.05 * toward.length() else NAN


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


func _tick(slot: Dictionary, delta: float) -> bool:
	if not slot.active:
		return false
	slot.age += delta
	if slot.age >= slot.life:
		slot.active = false
		_show(slot, false)
		return false
	return true


## Applies a new heat to the projectiles and auras already playing.
func set_power(power: float) -> void:
	for pool: Array[Dictionary] in [_orbs, _auras]:
		for slot: Dictionary in pool:
			if slot.active:
				_param(slot, "power", power)


func clear() -> void:
	for pool: Array[Dictionary] in [_orbs, _auras]:
		for slot: Dictionary in pool:
			slot.active = false
			_show(slot, false)
