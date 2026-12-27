# Pools of one-shot layers (flash, sparks, ring, cut, hit light). All are made
# up front; playing one only fills in its numbers.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")

const SHADERS: Dictionary = {
	"flash": [preload("res://view/effects/shaders/flash.gdshader"), 10, 4],
	"sparks": [preload("res://view/effects/shaders/sparks.gdshader"), 14, 5],
	"ring": [preload("res://view/effects/shaders/ring.gdshader"), 16, 2],
	"slash": [preload("res://view/effects/shaders/slash.gdshader"), 24, 6],
	# Depth-tested copies, so a fighter stands in front of them.
	"back_flash": [preload("res://view/effects/shaders/flash.gdshader"), 2, -4],
	"back_slash": [preload("res://view/effects/shaders/slash.gdshader"), 2, -3],
}
const LIGHT_COUNT: int = 3


class Layer:
	var node: Node3D
	var material: ShaderMaterial
	var age: float = 0.0
	var life: float = 0.0
	var delay: float = 0.0
	var peak: float = 0.0
	var active: bool = false


static var _copies: Dictionary = {}

var lights_allowed: bool = true
var _pools: Dictionary = {}
var _next: Dictionary = {}
var _lights: Array[Layer] = []


func _init() -> void:
	for kind: String in SHADERS:
		var pool: Array[Layer] = []
		for i: int in int(SHADERS[kind][1]):
			var layer := Layer.new()
			var mesh: Mesh = Meshes.sparks() if kind == "sparks" else Meshes.quad()
			var shader: Shader = SHADERS[kind][0]
			if kind.begins_with("back_"):
				shader = _behind(shader)
			layer.node = Meshes.node(mesh, shader, SHADERS[kind][2])
			layer.material = (layer.node as MeshInstance3D).material_override as ShaderMaterial
			layer.material.set_shader_parameter("noise", Textures.noise())
			add_child(layer.node)
			pool.append(layer)
		_pools[kind] = pool
		_next[kind] = 0
	for i: int in LIGHT_COUNT:
		var layer := Layer.new()
		var light := OmniLight3D.new()
		light.omni_range = 4.0
		light.shadow_enabled = false
		light.visible = false
		layer.node = light
		add_child(light)
		_lights.append(layer)


## The same shader, but hidden by whatever stands in front of it.
static func _behind(shader: Shader) -> Shader:
	if not _copies.has(shader):
		var copy := Shader.new()
		copy.code = shader.code.replace("depth_test_disabled, ", "")
		_copies[shader] = copy
	return _copies[shader]


## Takes the next layer of a pool, replacing the oldest when all are busy.
## params become shader values; life and delay are seconds.
func spawn(kind: String, at: Vector3, life: float, delay: float, params: Dictionary) -> void:
	var pool: Array = _pools[kind]
	var layer: Layer = pool[_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % pool.size()
	_start(layer, at, life, delay)
	for key: String in params:
		layer.material.set_shader_parameter(key, params[key])
	layer.material.set_shader_parameter("age", 0.0)
	if kind == "sparks":
		layer.material.set_shader_parameter("life", life)


## A short colored light that falls on the fighters around a hit.
func flare(at: Vector3, color: Color, energy: float, life: float) -> void:
	if not lights_allowed:
		return
	var oldest: Layer = _lights[0]
	for layer: Layer in _lights:
		if not layer.active:
			oldest = layer
			break
		if layer.age > oldest.age:
			oldest = layer
	_start(oldest, at, life, 0.0)
	oldest.peak = energy
	(oldest.node as OmniLight3D).light_color = color
	(oldest.node as OmniLight3D).light_energy = energy


func _start(layer: Layer, at: Vector3, life: float, delay: float) -> void:
	layer.node.position = at
	layer.age = 0.0
	layer.life = maxf(life, 0.001)
	layer.delay = delay
	layer.active = true
	layer.node.visible = delay <= 0.0


func advance(delta: float) -> void:
	for kind: String in _pools:
		for layer: Layer in _pools[kind]:
			if _step(layer, delta):
				layer.material.set_shader_parameter("age", clampf((layer.age - layer.delay) / layer.life, 0.0, 1.0))
	for layer: Layer in _lights:
		if _step(layer, delta):
			var left: float = 1.0 - clampf(layer.age / layer.life, 0.0, 1.0)
			(layer.node as OmniLight3D).light_energy = layer.peak * left * left


func _step(layer: Layer, delta: float) -> bool:
	if not layer.active:
		return false
	layer.age += delta
	if layer.age >= layer.delay + layer.life:
		layer.active = false
		layer.node.visible = false
		return false
	layer.node.visible = layer.age >= layer.delay
	return true


func active_count() -> int:
	var count: int = 0
	for kind: String in _pools:
		for layer: Layer in _pools[kind]:
			count += 1 if layer.active else 0
	return count


func clear() -> void:
	for kind: String in _pools:
		for layer: Layer in _pools[kind]:
			layer.active = false
			layer.node.visible = false
	for layer: Layer in _lights:
		layer.active = false
		layer.node.visible = false
