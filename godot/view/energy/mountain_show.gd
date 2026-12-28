# What is drawn over Five Finger Mountain's held scene: a sky dome, a column
# from the staff, the peak and the dark splashes where it lands. All of it comes
# from how far the scene has got.
extends Node3D

const Ultimate := preload("res://view/energy/ultimate_scene.gd")
const Scene := preload("res://view/energy/mountain_scene.gd")
const Effects := preload("res://view/effects/effects.gd")
const Peak := preload("res://view/energy/mountain_peak.gd")
const Shapes := preload("res://view/shapes.gd")
const LongStaff := preload("res://view/energy/long_staff.gd")
const Flat := preload("res://view/energy/flat.gd")
const Textures := preload("res://view/effects/textures.gd")

## How high the peak's foot hangs, and the staff's top that it grows from.
const HANGS: float = 3.6
const TOP: float = 1.86
const INK := Color(0.07, 0.08, 0.09)
const SPLASHES: int = 14
const WOOD := Color(0.36, 0.24, 0.14)
const ROCK := Color(0.4, 0.42, 0.42)

const SKY: String = """
shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
uniform float drift = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 way;
void vertex() { way = normalize(VERTEX); }
void fragment() {
	// Once round in a whole number of pictures, so that no seam shows.
	vec2 p = vec2(atan(way.z, way.x) / TAU, way.y);
	float wash = texture(noise, p * vec2(2.0, 1.6) + vec2(drift, 0.0)).r * 0.65
			+ texture(noise, p * vec2(5.0, 3.5) - vec2(drift * 0.5, 0.0)).r * 0.35;
	float high = smoothstep(0.0, 0.7, way.y);
	// Paper at the floor, ink gathering upward in uneven washes.
	vec3 sky = mix(vec3(0.42, 0.42, 0.39), vec3(0.2, 0.23, 0.25), high);
	float ink = smoothstep(0.48, 0.68, wash + high * 0.12);
	float cloud = smoothstep(0.52, 0.7, texture(noise, p * vec2(3.0, 7.0) + vec2(drift * 2.0, 0.3)).r);
	ALBEDO = mix(mix(sky, vec3(0.09, 0.11, 0.13), ink * 0.75), vec3(0.6, 0.61, 0.57),
			cloud * (1.0 - smoothstep(0.08, 0.4, way.y)) * 0.7);
	ALPHA = amount * smoothstep(-0.12, 0.08, way.y);
}
"""

var _sky := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _column: MeshInstance3D
## His own staff growing, in place of the plain column where there is art.
var _long: MeshInstance3D = LongStaff.make()
var _column_paint: StandardMaterial3D = Shapes.material(WOOD)
var _peak := Peak.new()
var _ink: Array[MeshInstance3D] = []
var _ink_paint := StandardMaterial3D.new()
var _flung := Flat.new()
var _playing: bool = false


func _init() -> void:
	var dome := SphereMesh.new()
	dome.radius = 45.0
	dome.height = 90.0
	_sky.mesh = dome
	var shader := Shader.new()
	shader.code = SKY
	_paint.shader = shader
	_paint.set_shader_parameter("noise", Textures.noise())
	_paint.render_priority = -2
	_sky.material_override = _paint
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sky)
	_column = Shapes.cylinder(self, 1.0, 1.0, _column_paint, Vector3.ZERO)
	add_child(_peak)
	if _long != null:
		add_child(_long)
	_ink_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ink_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ink_paint.albedo_color = INK
	for i: int in SPLASHES:
		var node := MeshInstance3D.new()
		node.mesh = _blot(i)
		node.material_override = _ink_paint
		add_child(node)
		_ink.append(node)
	add_child(_flung)
	visible = false


# A ragged blot a meter or so across, flat on the floor, its spatter thrown
# along its own x.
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
	for k: int in 4:
		var at := Vector3(1.5 + 0.35 * k, 0.0, 0.3 * sin(seed_of * 3.0 + k * 2.0))
		var size: float = 0.14 - 0.025 * k
		points.append_array([at + Vector3(size, 0.0, 0.0), at + Vector3(-size, 0.0, size),
				at + Vector3(-size, 0.0, -size)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func draw(state: Dictionary, rules: Dictionary, blend: float, effects: Effects) -> void:
	var t: float = Ultimate.time(state, rules, blend)
	if not _playing:
		_playing = true
		effects.stop_trails()
	visible = true
	var spots: Dictionary = Scene.places(state, rules)
	var to: Vector3 = spots.to
	_sky.position = to
	_paint.set_shader_parameter("amount", smoothstep(float(Scene.GROW), float(Scene.GROW) + 70.0, t)
			* (1.0 - smoothstep(float(Scene.LAND) + 8.0, float(Scene.EASED) + 30.0, t)))
	_paint.set_shader_parameter("drift", t * 0.004)
	_grow(t, spots)
	_splash(t, to)


# The staff runs up from where it is planted, swells into the peak and carries it
# over the other, then lets it fall.
func _grow(t: float, spots: Dictionary) -> void:
	var plant: Vector3 = spots.plant
	var to: Vector3 = spots.to
	var rise: float = smoothstep(float(Scene.GROW), float(Scene.GROW) + 80.0, t)
	var swell: float = smoothstep(float(Scene.GROW) + 45.0, float(Scene.GROW) + 125.0, t)
	var over: float = smoothstep(float(Scene.GROW) + 90.0, float(Scene.GROW) + 150.0, t)
	var fall: float = clampf((t - float(Scene.DROP)) / float(Scene.LAND - Scene.DROP), 0.0, 1.0)
	fall *= fall * fall
	var foot: Vector3 = plant.lerp(to, over)
	foot.y = lerpf(lerpf(TOP, HANGS, rise), 0.0, fall)
	var left: float = 1.0 - smoothstep(float(Scene.LAND) + 14.0, float(Scene.EASED), t)
	_peak.position = foot
	_peak.scale = Vector3.ONE * maxf(swell, 0.001)
	_peak.visible = swell > 0.0 and left > 0.0
	_peak.fade(left)
	# The column lets go of the peak before it falls.
	var held: float = 1.0 - smoothstep(float(Scene.DROP) - 22.0, float(Scene.DROP) - 6.0, t)
	var high: float = lerpf(TOP, HANGS, rise) - TOP
	var top: Vector3 = plant.lerp(foot, over)
	top.y = TOP + high
	var base := Vector3(plant.x, TOP - 0.05, plant.z)
	var along: Vector3 = top - base
	var shown: bool = high > 0.02 and held > 0.0 and along.length() > 0.02
	var radius: float = lerpf(0.0225, 0.42, swell) * held
	_column.visible = shown and _long == null
	if _long != null:
		_long.visible = false
		if shown:
			_long.span(base, top, radius, 0.5 * swell)
	elif shown:
		_column_paint.albedo_color = WOOD.lerp(ROCK, swell)
		var up: Vector3 = along.normalized()
		var side: Vector3 = up.cross(Vector3.BACK).normalized()
		_column.transform = Transform3D(Basis(side * radius, up * along.length(),
				side.cross(up) * radius), (base + top) * 0.5)


# Ink thrown out low over the floor as it lands, drying away.
func _splash(t: float, at: Vector3) -> void:
	var since: float = t - float(Scene.LAND)
	var left: float = 1.0 - smoothstep(30.0, 75.0, since)
	for i: int in SPLASHES:
		var node: MeshInstance3D = _ink[i]
		node.visible = since >= 0.0 and left > 0.0
		if not node.visible:
			continue
		var angle: float = i * 2.39996
		var far: float = (0.5 + 0.16 * (i % 5) * 2.0) * smoothstep(0.0, 14.0, since)
		var size: float = (0.42 - 0.05 * (i % 5)) * (0.3 + 0.7 * smoothstep(0.0, 10.0, since))
		node.position = at + Vector3(cos(angle) * (0.9 + far), 0.012 + 0.0004 * i,
				sin(angle) * (0.9 + far))
		node.rotation.y = -angle
		node.scale = Vector3(size, 1.0, size)
	_ink_paint.albedo_color = Color(INK, 0.82 * left)
	# Drops flung up and falling back.
	var flight: float = since / 24.0
	if since >= 0.0 and flight < 1.0:
		_flung.color = Color(INK, 0.9 * (1.0 - flight * flight))
		for i: int in 22:
			var angle: float = i * 2.39996
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var reach: float = 1.2 + 0.13 * (i % 9)
			var high: float = 0.6 + 0.11 * (i % 7)
			var head: Vector3 = at + out * (1.0 + reach * flight) \
					+ Vector3.UP * high * 4.0 * flight * (1.0 - flight)
			var back: Vector3 = out * 0.18 + Vector3.UP * high * (0.5 - flight) * 0.5
			_flung.stroke(head - back, head, 0.09, Vector3(-out.z, 0.0, out.x).cross(back).normalized())
	_flung.flush()


func stop(_effects: Effects) -> void:
	if _playing:
		clear()


func clear() -> void:
	_playing = false
	visible = false
