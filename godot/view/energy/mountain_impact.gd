# What the landing throws up: after a short hold a heavy ring of ink and dust
# runs out along the floor with small stones, over blots that dry away.
extends Node3D

const Flat := preload("res://view/energy/flat.gd")

const INK := Color(0.07, 0.08, 0.09)
const DUST := Color(0.2, 0.19, 0.18)
const BLOTS: int = 14
const PUFFS: int = 30
const STONES: int = 16

var _blots: Array[MeshInstance3D] = []
var _puffs: Array[MeshInstance3D] = []
var _stones: Array[MeshInstance3D] = []
var _ring := MeshInstance3D.new()
var _drops := Flat.new()
var _ink: StandardMaterial3D = _paint(INK)
var _dust: StandardMaterial3D = _paint(DUST)
var _rim: StandardMaterial3D = _paint(INK)


static func _paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


func _init() -> void:
	for i: int in BLOTS:
		_blots.append(_add(_blot(i), _ink))
	var torn: Array[ArrayMesh] = [_splash(1), _splash(2), _splash(3), _splash(4), _splash(5)]
	var flung: StandardMaterial3D = _dust
	flung.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flung.billboard_keep_scale = true
	for i: int in PUFFS:
		_puffs.append(_add(torn[i % torn.size()], flung))
	var stone := SphereMesh.new()
	stone.radius = 0.08
	stone.height = 0.12
	stone.radial_segments = 5
	stone.rings = 2
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.12, 0.13, 0.13)
	for i: int in STONES:
		_stones.append(_add(stone, rock))
	_ring.mesh = _ragged()
	_ring.material_override = _rim
	add_child(_ring)
	add_child(_drops)
	visible = false


func _add(mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	add_child(node)
	return node


# A ring one meter in radius with a torn outer edge, flat on the floor.
static func _ragged() -> ArrayMesh:
	var points := PackedVector3Array()
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for k: int in 64:
		var out := Vector3(cos(TAU * k / 64.0), 0.0, sin(TAU * k / 64.0))
		inner.append(out * (0.82 + 0.06 * sin(k * 1.7)))
		outer.append(out * (1.0 + 0.16 * absf(sin(k * 2.9)) + (0.22 if k % 9 == 0 else 0.0)))
	for k: int in 64:
		var n: int = (k + 1) % 64
		points.append_array([inner[k], outer[k], outer[n], inner[k], outer[n], inner[n]])
	return _mesh(points)


# A torn splash of ink upright in the plane, a meter or so in radius: uneven
# tongues round a ragged heart, and drops flung off it.
static func _splash(seed_of: int) -> ArrayMesh:
	var chance := RandomNumberGenerator.new()
	chance.seed = seed_of
	var points := PackedVector3Array()
	var rim: Array[Vector3] = []
	for k: int in 26:
		var angle: float = TAU * (k + chance.randf_range(-0.35, 0.35)) / 26.0
		var out: float = chance.randf_range(0.3, 0.75)
		if chance.randf() < 0.22:
			out = chance.randf_range(1.1, 1.8)
		rim.append(Vector3(cos(angle), sin(angle) * 0.7, 0.0) * out)
	for k: int in 26:
		points.append_array([Vector3.ZERO, rim[k], rim[(k + 1) % 26]])
	for k: int in 6:
		var angle: float = chance.randf() * TAU
		var at: Vector3 = Vector3(cos(angle), sin(angle) * 0.7, 0.0) * chance.randf_range(1.2, 2.2)
		var small: float = chance.randf_range(0.07, 0.2)
		var along: Vector3 = at.normalized() * small * 2.2
		var side: Vector3 = Vector3(-along.y, along.x, 0.0).normalized() * small * 0.6
		points.append_array([at + along, at + side, at - side])
		points.append_array([at - along * 0.3, at - side, at + side])
	return _mesh(points)


# A ragged blot a meter or so across, its spatter thrown along its own x.
static func _blot(seed_of: int) -> ArrayMesh:
	var points := PackedVector3Array()
	var rim: Array[Vector3] = []
	for k: int in 22:
		var angle: float = TAU * k / 22.0
		var out: float = 0.6 + 0.4 * absf(sin(k * 2.7 + seed_of)) \
				+ (0.9 if (k + seed_of) % 7 == 0 else 0.0) * maxf(cos(angle), 0.0)
		rim.append(Vector3(cos(angle) * out, 0.0, sin(angle) * out * 0.6))
	for k: int in 22:
		points.append_array([Vector3.ZERO, rim[k], rim[(k + 1) % 22]])
	return _mesh(points)


static func _mesh(points: PackedVector3Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## since counts ticks from the start of the ring; at is where it landed. The
## blots are there from the landing itself.
func show_at(since: float, hold: float, at: Vector3) -> void:
	visible = since + hold >= 0.0 and since < 80.0
	if not visible:
		return
	position = at
	var dried: float = 1.0 - smoothstep(30.0, 75.0, since)
	_ink.albedo_color = Color(INK, 0.82 * dried)
	for i: int in BLOTS:
		var angle: float = i * 2.39996
		var far: float = (0.5 + 0.32 * (i % 5)) * smoothstep(-hold, 12.0, since)
		var size: float = (0.46 - 0.05 * (i % 5)) * (0.4 + 0.6 * smoothstep(-hold, 8.0, since))
		_blots[i].position = Vector3(cos(angle) * (1.3 + far), 0.012 + 0.0004 * i,
				sin(angle) * (1.3 + far))
		_blots[i].rotation.y = -angle
		_blots[i].scale = Vector3(size, 1.0, size)
	var run: float = 1.0 - pow(1.0 - clampf(since / 34.0, 0.0, 1.0), 2.5)
	var left: float = 1.0 - smoothstep(12.0, 44.0, since)
	_ring.visible = since >= 0.0 and left > 0.0
	_ring.scale = Vector3.ONE * (1.4 + 3.4 * run)
	_ring.position.y = 0.03
	_rim.albedo_color = Color(INK, 0.85 * left)
	_dust.albedo_color = Color(DUST, 0.6 * (1.0 - smoothstep(14.0, 50.0, since)))
	for i: int in PUFFS:
		var angle: float = i * TAU / PUFFS + (i % 3) * 0.09
		_puffs[i].visible = since >= 0.0 and since < 50.0
		var out: float = 1.5 + (2.6 + 0.35 * (i % 5)) * run
		var size: float = (0.13 + 0.06 * (i % 4)) * (1.0 + 1.1 * run)
		_puffs[i].position = Vector3(cos(angle) * out, size * 0.5 + 0.012 * (since if since > 0.0 else 0.0),
				sin(angle) * out)
		_puffs[i].scale = Vector3(size, size, size)
	var flight: float = since / 34.0
	for i: int in STONES:
		var angle: float = i * 2.39996 + 0.7
		var high: float = 0.5 + 0.17 * (i % 6)
		var out: float = 1.4 + (0.9 + 0.2 * (i % 7)) * clampf(flight, 0.0, 1.0)
		_stones[i].visible = since >= 0.0 and dried > 0.0
		_stones[i].position = Vector3(cos(angle) * out,
				maxf(high * 4.0 * flight * (1.0 - flight), 0.05), sin(angle) * out)
		_stones[i].scale = Vector3.ONE * (0.6 + 0.25 * (i % 4)) * dried
		_stones[i].rotation = Vector3.ONE * (minf(flight, 1.0) * (3.0 + i))
	_drops.flush()
	var spray: float = since / 24.0
	if spray >= 0.0 and spray < 1.0:
		_drops.color = Color(INK, 0.9 * (1.0 - spray * spray))
		for i: int in 22:
			var angle: float = i * 2.39996
			var way := Vector3(cos(angle), 0.0, sin(angle))
			var high: float = 0.6 + 0.11 * (i % 7)
			var head: Vector3 = way * (1.5 + (1.2 + 0.13 * (i % 9)) * spray) \
					+ Vector3.UP * high * 4.0 * spray * (1.0 - spray)
			var back: Vector3 = way * 0.18 + Vector3.UP * high * (0.5 - spray) * 0.5
			_drops.stroke(head - back + at, head + at, 0.09,
					Vector3(-way.z, 0.0, way.x).cross(back).normalized())
	_drops.position = -at
	_drops.flush()
