# Cracks in the floor where a slam lands, which stay for the round, and a low
# ring of dust rolling out. Both are drawn from the tick they were born in.
extends Node3D

const CRACKS := preload("res://view/stage/cracks.gdshader")
const DUST := preload("res://view/stage/low_dust.gdshader")
## No more cracks than this in one round; the oldest goes.
const MOST: int = 4
## Meters across a slam's cracks.
const WIDE: float = 2.4
const DUST_TICKS: int = 42
const DUST_HIGH: float = 0.34

## [node, tick] for each, oldest first.
var cracked: Array = []
## [node, tick, size] for each still rolling.
var rolling: Array = []


func crack(at: Vector3, seed: float, tick: int) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * WIDE
	var node: MeshInstance3D = _node(quad, CRACKS, seed)
	node.position = Vector3(at.x, 0.012, at.z)
	cracked.append([node, tick])
	if cracked.size() > MOST:
		_drop(cracked.pop_front())


func dust(at: Vector3, seed: float, tick: int, size: float) -> void:
	var band := CylinderMesh.new()
	band.top_radius = 1.0
	band.bottom_radius = 1.0
	band.height = DUST_HIGH
	band.cap_top = false
	band.cap_bottom = false
	band.rings = 1
	var node: MeshInstance3D = _node(band, DUST, seed)
	node.position = Vector3(at.x, DUST_HIGH * 0.5, at.z)
	node.visible = false
	rolling.append([node, tick, size])


func draw(tick: int) -> void:
	forget(tick)
	for one: Array in rolling:
		var node: MeshInstance3D = one[0]
		var part: float = clampf(float(tick - int(one[1])) / DUST_TICKS, 0.0, 1.0)
		var out: float = (0.35 + 1.5 * (1.0 - pow(1.0 - part, 2.5))) * float(one[2])
		node.visible = true
		node.scale = Vector3(out, float(one[2]), out)
		(node.material_override as ShaderMaterial).set_shader_parameter("age", part)


## Takes back what a match gone back has not yet seen, and dust that has settled.
func forget(tick: int) -> void:
	cracked = cracked.filter(func(one: Array) -> bool: return tick >= int(one[1]) or _drop(one))
	rolling = rolling.filter(func(one: Array) -> bool:
		var age: int = tick - int(one[1])
		return (age >= 0 and age < DUST_TICKS) or _drop(one))


func clear() -> void:
	for one: Array in cracked + rolling:
		_drop(one)
	cracked.clear()
	rolling.clear()


func _drop(one: Array) -> bool:
	(one[0] as Node).queue_free()
	return false


func _node(mesh: Mesh, shader: Shader, seed: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("seed", seed * 40.0)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
