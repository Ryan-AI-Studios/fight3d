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
	"dust": [preload("res://view/effects/shaders/dust.gdshader"), 6, 3],
	# Depth-tested copies, so a fighter stands in front of them.
	"back_flash": [preload("res://view/effects/shaders/flash.gdshader"), 6, -4],
	"back_slash": [preload("res://view/effects/shaders/slash.gdshader"), 12, -3],
	"rich": [preload("res://view/effects/shaders/rich.gdshader"), 8, 8],
	"back_rich": [preload("res://view/effects/shaders/rich.gdshader"), 8, -5],
	"puff": [preload("res://view/effects/shaders/puff.gdshader"), 6, 3],
	"strands": [preload("res://view/effects/shaders/strands.gdshader"), 4, 5],
	"back_strands": [preload("res://view/effects/shaders/strands.gdshader"), 6, 4],
	"chips": [preload("res://view/effects/shaders/chips.gdshader"), 3, 0],
}
const LIGHT_COUNT: int = 3
## Seconds after a contact at which its middle starts to open, and is open.
const OPEN_FROM: float = 4.1 / 60.0
const OPEN_BY: float = 6.5 / 60.0


class Layer:
	var node: Node3D
	var material: ShaderMaterial
	var age: float = 0.0
	var life: float = 0.0
	var delay: float = 0.0
	var peak: float = 0.0
	var rise: float = 0.0
	var active: bool = false
	## The values the last spawn set, so the next one can undo the rest.
	var values: Dictionary = {}


static var _copies: Dictionary = {}

var lights_allowed: bool = true
var _pools: Dictionary = {}
var _lights: Array[Layer] = []


func _init() -> void:
	for kind: String in SHADERS:
		var pool: Array[Layer] = []
		for i: int in int(SHADERS[kind][1]):
			var layer := Layer.new()
			var mesh: Mesh = Meshes.sparks() if kind in ["sparks", "chips"] else Meshes.quad()
			if kind.ends_with("strands"):
				mesh = Meshes.strands()
			var shader: Shader = SHADERS[kind][0]
			if kind.begins_with("back_"):
				shader = _behind(shader)
			layer.node = Meshes.node(mesh, shader, SHADERS[kind][2])
			layer.material = (layer.node as MeshInstance3D).material_override as ShaderMaterial
			layer.material.set_shader_parameter("noise", Textures.noise())
			add_child(layer.node)
			pool.append(layer)
		_pools[kind] = pool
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


## An idle layer of the pool, or the one that has been playing longest.
func _pick(pool: Array) -> Layer:
	var oldest: Layer = pool[0]
	for layer: Layer in pool:
		if not layer.active:
			return layer
		if layer.age > oldest.age:
			oldest = layer
	return oldest


## params become shader values; life and delay are seconds. A value the layer
## was given before and is not given now goes back to the shader's default.
func spawn(kind: String, at: Vector3, life: float, delay: float, params: Dictionary) -> void:
	var layer: Layer = _pick(_pools[kind])
	_start(layer, at, life, delay)
	for key: String in layer.values:
		if not params.has(key):
			layer.material.set_shader_parameter(key, null)
	layer.values = params.duplicate()
	for key: String in params:
		layer.material.set_shader_parameter(key, params[key])
	layer.material.set_shader_parameter("age", 0.0)
	layer.material.set_shader_parameter("hole", 0.0)
	if kind in ["sparks", "chips"] or kind.ends_with("strands"):
		layer.material.set_shader_parameter("life", layer.life)


## Takes the white and the heat out of layers already playing.
func calm(power: float) -> void:
	for kind: String in _pools:
		for layer: Layer in _pools[kind]:
			if not layer.active:
				continue
			# Kept, so that a later call starts from what is on screen.
			if layer.values.has("white"):
				layer.values["white"] = 0.0
				layer.material.set_shader_parameter("white", 0.0)
			if layer.values.has("power"):
				layer.values["power"] = minf(layer.values["power"], power)
				layer.material.set_shader_parameter("power", layer.values["power"])


## A short colored light that falls on the fighters around a hit.
## reach is how far it lights. With rise set it comes up over that many seconds
## and then goes out evenly; without, it is at its peak at once.
func flare(at: Vector3, color: Color, energy: float, life: float, reach: float = 4.0,
		rise: float = 0.0) -> void:
	if not lights_allowed:
		return
	var light: Layer = _pick(_lights)
	_start(light, at, life, 0.0)
	light.peak = energy
	light.rise = rise
	var omni := light.node as OmniLight3D
	omni.light_color = color
	omni.omni_range = reach
	omni.light_energy = energy if rise <= 0.0 else 0.0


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
				# Big contacts open over the one who was hit, a few ticks in.
				if layer.values.has("hole_low"):
					layer.material.set_shader_parameter("hole", smoothstep(OPEN_FROM, OPEN_BY, layer.age))
	for layer: Layer in _lights:
		if _step(layer, delta):
			var left: float = 1.0 - clampf(layer.age / layer.life, 0.0, 1.0)
			(layer.node as OmniLight3D).light_energy = layer.peak * (left * left if layer.rise <= 0.0
					else left * minf(layer.age / layer.rise, 1.0))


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
