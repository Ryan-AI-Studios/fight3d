# The few meshes every effect is drawn with, built once and shared.
extends RefCounted

const SPARK_COUNT: int = 64
const TRAIL_POINTS: int = 32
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
