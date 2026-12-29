# What is left of the stone copy as it breaks: rough pieces of the same stone,
# which fall, lie a moment and sink, and a low dull dust. Everything follows from
# the age it is asked for, so nothing is stepped and it looks the same every time.
extends Node3D

const Arena := preload("res://view/effects/arena_mood.gd")
const Stone := preload("res://view/monkey/stone.gdshader")

## Ticks from the break until nothing is left.
const TICKS: float = 30.0
const SINKS: float = 22.0
## Meters a second squared: stone that drops with weight, on the short way down.
const FALL: float = 30.0
const DUST: int = 6
## Rubble over the size of the part it comes from.
const BIGGER: float = 1.25
const DUST_SHADE := Color(0.55, 0.53, 0.5)

var _pieces: Array[MeshInstance3D] = []
## Per piece: where it starts, where it drifts, its size and how it turns.
var _from: Array[Vector3] = []
var _drift: Array[Vector3] = []
var _size: Array[float] = []
var _turn: Array[Vector3] = []
var _dust: Array[MeshInstance3D] = []
var _rocks: Array[Mesh] = []
var _centre := Vector3.ZERO


## pieces is [[place, size], ...] in the world, centre the copy's feet.
func take(pieces: Array, centre: Vector3) -> void:
	if _rocks.is_empty():
		_make()
	_centre = centre
	_from.clear()
	_drift.clear()
	_size.clear()
	_turn.clear()
	for n: int in pieces.size():
		if n >= _pieces.size():
			var made := MeshInstance3D.new()
			made.set_layer_mask_value(Arena.MODEL_LAYER, true)
			# The same stone, with nothing painted on it and nothing broken away.
			var stone := ShaderMaterial.new()
			stone.shader = Stone
			made.material_override = stone
			add_child(made)
			_pieces.append(made)
		_pieces[n].mesh = _rocks[n % _rocks.size()]
		var at: Vector3 = pieces[n][0]
		var out: Vector3 = (at - centre) * Vector3(1.0, 0.0, 1.0)
		_from.append(at)
		_drift.append(out * 0.9 + Vector3(sin(n * 2.4), 0.0, cos(n * 3.7)) * 0.25)
		_size.append(float(pieces[n][1]) * BIGGER)
		_turn.append(Vector3(sin(n * 1.7), sin(n * 2.9), sin(n * 4.3)) * 7.0)
	for n: int in _pieces.size():
		_pieces[n].visible = n < pieces.size()


## Draws it as it is age ticks after the break.
func at(age: float) -> void:
	for n: int in _from.size():
		var size: float = _size[n]
		# The seconds it has fallen: it stops where it reaches the floor.
		var lands: float = sqrt(2.0 * maxf(_from[n].y - size * 0.6, 0.0) / FALL)
		var fallen: float = minf(age / 60.0, lands)
		var place: Vector3 = _from[n] + _drift[n] * fallen
		place.y = maxf(_from[n].y - 0.5 * FALL * fallen * fallen, size * 0.6)
		place.y -= size * 1.8 * clampf((age - SINKS) / (TICKS - SINKS), 0.0, 1.0)
		_pieces[n].transform = Transform3D(Basis.from_euler(_turn[n] * fallen)
				.scaled(Vector3.ONE * size), place)
	var part: float = age / TICKS
	for n: int in DUST:
		var round_to: float = TAU * n / DUST
		var out: float = 0.15 + 0.4 * sqrt(part)
		_dust[n].position = _centre + Vector3(cos(round_to) * out, 0.1 + 0.08 * sin(n * 2.1)
				+ 0.1 * part, sin(round_to) * out)
		_dust[n].scale = Vector3.ONE * (0.25 + 0.35 * sqrt(part))
		var shade: StandardMaterial3D = _dust[n].material_override
		shade.albedo_color = Color(DUST_SHADE, 0.55 * minf(age / 4.0, 1.0) * (1.0 - part))


# Four rough rocks about a meter across, and the soft puffs of the dust.
func _make() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for n: int in 4:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 7
		ball.rings = 3
		var arrays: Array = ball.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var places: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var moved: Dictionary = {}
		var rock := SurfaceTool.new()
		rock.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Flat faces: each corner again for each face, and no smoothing between.
		rock.set_smooth_group(-1)
		for index: int in places:
			var point: Vector3 = points[index]
			var key: Vector3i = Vector3i((point * 1000.0).round())
			if not moved.has(key):
				moved[key] = point * random.randf_range(0.65, 1.45)
			rock.set_uv(Vector2(point.x + point.z, point.y))
			rock.add_vertex(moved[key])
		rock.generate_normals()
		rock.generate_tangents()
		_rocks.append(rock.commit())
	var soft := GradientTexture2D.new()
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	for n: int in DUST:
		var puff := MeshInstance3D.new()
		puff.mesh = QuadMesh.new()
		var shade := StandardMaterial3D.new()
		shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shade.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		shade.billboard_keep_scale = true
		shade.albedo_texture = soft
		puff.material_override = shade
		add_child(puff)
		_dust.append(puff)
