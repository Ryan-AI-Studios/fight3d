# The few meshes every effect is drawn with, built once and shared.
extends RefCounted

const SPARK_COUNT: int = 64
const TRAIL_POINTS: int = 32
const STRAND_COUNT: int = 96
const STRAND_SEGMENTS: int = 8
## Effects are moved by their shaders, so the engine must never cull them away.
const EVERYWHERE := AABB(Vector3(-50.0, -10.0, -50.0), Vector3(100.0, 40.0, 100.0))

static var _cache: Dictionary = {}


static func quad() -> Mesh:
	if not _cache.has("quad"):
		var mesh := QuadMesh.new()
		mesh.size = Vector2.ONE
		_cache.quad = mesh
	return _cache.quad


static func screen_quad() -> Mesh:
	if not _cache.has("screen"):
		var mesh := QuadMesh.new()
		mesh.size = Vector2(2.0, 2.0)
		_cache.screen = mesh
	return _cache.screen


## One quad per spark. Its random numbers ride along in CUSTOM0.
static func sparks() -> Mesh:
	if _cache.has("sparks"):
		return _cache.sparks
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for i: int in SPARK_COUNT:
		# Angles are spread evenly first, so a burst never leaves a bald side.
		var data := Color(fposmod(i * 0.618034, 1.0), random.randf(), random.randf(), random.randf())
		for corner: int in [0, 1, 2, 0, 2, 3]:
			var at := Vector2(-0.5 if corner == 0 or corner == 3 else 0.5, -0.5 if corner < 2 else 0.5)
			tool.set_custom(0, data)
			tool.set_uv(at + Vector2(0.5, 0.5))
			tool.add_vertex(Vector3(at.x, at.y, 0.0))
	_cache.sparks = tool.commit()
	return _cache.sparks


## One narrow strip per curved spark. Vertex x runs from tail 0 to head 1, y
## across; its random numbers ride along in CUSTOM0.
static func strands() -> Mesh:
	if _cache.has("strands"):
		return _cache.strands
	var random := RandomNumberGenerator.new()
	random.seed = 19
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for i: int in STRAND_COUNT:
		var data := Color(fposmod(i * 0.618034, 1.0), random.randf(), random.randf(), random.randf())
		for part: int in STRAND_SEGMENTS:
			var from: float = float(part) / STRAND_SEGMENTS
			var to: float = float(part + 1) / STRAND_SEGMENTS
			for at: Vector2 in [Vector2(from, -0.5), Vector2(to, -0.5), Vector2(to, 0.5),
					Vector2(from, -0.5), Vector2(to, 0.5), Vector2(from, 0.5)]:
				tool.set_custom(0, data)
				tool.add_vertex(Vector3(at.x, at.y, 0.0))
	_cache.strands = tool.commit()
	return _cache.strands


## A strip whose vertex x is the point number and y the side of the blade.
static func trail() -> Mesh:
	if _cache.has("trail"):
		return _cache.trail
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in TRAIL_POINTS:
		for side: int in 2:
			tool.set_uv(Vector2(float(i) / (TRAIL_POINTS - 1), side))
			tool.add_vertex(Vector3(i, side, 0.0))
	_cache.trail = tool.commit()
	return _cache.trail


static func strip() -> Mesh:
	if _cache.has("strip"):
		return _cache.strip
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1),
			Vector2(0, 1)]:
		tool.set_uv(corner)
		tool.add_vertex(Vector3(corner.x, corner.y, 0.0))
	_cache.strip = tool.commit()
	return _cache.strip


static func node(mesh: Mesh, shader: Shader, priority: int) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	result.mesh = mesh
	result.material_override = material
	result.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	result.custom_aabb = EVERYWHERE
	result.visible = false
	return result


## The screen angle of a velocity, or NAN when it runs too nearly along the
## camera's line to have one, so the last angle should stay.
static func screen_turn(view: Basis, velocity: Vector3) -> float:
	var toward: Vector3 = view.inverse() * velocity
	var flat: float = Vector2(toward.x, toward.y).length()
	return atan2(toward.y, toward.x) if flat > 0.001 and flat > 0.05 * toward.length() else NAN
