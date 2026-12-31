# Cracks in the floor where a slam lands, which stay for the round, and a low
# ring of dust rolling out. Both are drawn from the tick they were born in.
extends Node3D

const CRACKS := preload("res://view/stage/cracks.gdshader")
const DUST := preload("res://view/stage/low_dust.gdshader")
## No more cracks than this in one round; the oldest goes.
const MOST: int = 4
## Meters across a slam's cracks.
const WIDE: float = 2.4
const DUST_TICKS: int = 24
## One puff, in meters: no dust stands higher than about 0.4.
const DUST_HIGH: float = 0.34
const DUST_WIDE: float = 0.62
const PUFFS: int = 22
## The dust's share of its strength: at full its pale ring over the dark floor
## counts as a flash. A busy match sits close to the limit with these, so a
## change to the dust, to the shadows or to the staff has to run
## tests/flash_match.gd again, for each of its seeds.
const FULL: float = 0.5
## A landing's share, or a launcher's feet: less than a slam's.
const LANDING_FULL: float = 0.3
## Both with reduced flash.
const CALM: float = 0.3

## [node, tick] for each, oldest first.
var cracked: Array = []
## [node, tick, size] for each still rolling.
var rolling: Array = []
## True with reduced flash.
var calm: bool = false


func crack(at: Vector3, seed: float, tick: int) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * WIDE
	var node: MeshInstance3D = _node(quad, CRACKS, seed)
	node.position = Vector3(at.x, 0.012, at.z)
	cracked.append([node, tick])
	if cracked.size() > MOST:
		_drop(cracked.pop_front())


## Low puffs running out along the floor on all sides.
func dust(at: Vector3, seed: float, tick: int, size: float, strength: float = 0.9) -> void:
	var ring := Node3D.new()
	ring.position = Vector3(at.x, 0.0, at.z)
	ring.visible = false
	add_child(ring)
	var quad := QuadMesh.new()
	for i: int in PUFFS:
		var puff: MeshInstance3D = _node(quad, DUST, seed + i * 0.137, ring)
		# Each its own way out, speed and bulk.
		var way: float = (i + 0.6 * _mix(seed, i)) * TAU / PUFFS
		puff.set_meta("way", Vector3(cos(way), 0.0, sin(way)))
		puff.set_meta("far", 0.75 + 0.5 * _mix(seed, i + 31))
		puff.set_meta("bulk", 0.8 + 0.4 * _mix(seed, i + 67))
		puff.set_meta("strength", strength)
	rolling.append([ring, tick, size])


func draw(tick: int) -> void:
	forget(tick)
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	for one: Array in rolling:
		var ring: Node3D = one[0]
		var part: float = clampf(float(tick - int(one[1])) / DUST_TICKS, 0.0, 1.0)
		var size: float = one[2]
		var run: float = 1.0 - pow(1.0 - part, 2.2)
		ring.visible = true
		for puff: MeshInstance3D in ring.get_children():
			var way: Vector3 = puff.get_meta("way")
			var out: float = (0.35 + 1.15 * run * float(puff.get_meta("far"))) * size
			# Those between the camera and the body stay lower, clear of his face.
			var front: float = 0.0
			var across: float = 0.0
			if camera != null:
				var to_eye: Vector3 = camera.global_position - ring.global_position
				front = maxf(way.dot(Vector3(to_eye.x, 0.0, to_eye.z).normalized()), 0.0)
				across = way.dot(camera.global_basis.x)
			# Swells as it sets out, then shrinks.
			var full: float = float(puff.get_meta("bulk")) * size * minf(0.6 + part * 2.0, 1.0) \
					* (1.0 - 0.45 * smoothstep(0.45, 1.0, part))
			var high: float = DUST_HIGH * full * (1.0 - 0.3 * front)
			puff.scale = Vector3(DUST_WIDE * full, high, 1.0)
			puff.position = way * out + Vector3.UP * high * 0.5
			var material := puff.material_override as ShaderMaterial
			var share: float = CALM if calm else (FULL if size >= 1.0 else LANDING_FULL)
			material.set_shader_parameter("strength", float(puff.get_meta("strength")) * share)
			material.set_shader_parameter("age", part)
			material.set_shader_parameter("outward", across)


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


static func _mix(seed: float, i: int) -> float:
	return fposmod(sin(seed * 91.7 + i * 12.9898) * 43758.5453, 1.0)


func _node(mesh: Mesh, shader: Shader, seed: float, under: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("seed", seed * 40.0)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(under if under != null else self).add_child(node)
	return node
