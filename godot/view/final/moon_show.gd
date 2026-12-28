# What Up You Go adds to the arena: the night that comes over its sky, the ink
# clouds the staff runs through, the moon, and afterwards the moon left small in
# the day with a speck on its edge.
extends Node3D

const Scene := preload("res://view/final/moon_scene.gd")
const Line := preload("res://view/final/final_scene.gd")
const Textures := preload("res://view/effects/textures.gd")
const Units := preload("res://view/units.gd")

const SKY_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
uniform float whole = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying vec3 way;
void vertex() { way = normalize(VERTEX); }
void fragment() {
	vec2 p = vec2(atan(way.z, way.x), asin(clamp(way.y, -1.0, 1.0)));
	float grain = texture(noise, p * vec2(0.8, 5.0)).r;
	float wash = smoothstep(0.45, 0.8, texture(noise, p * 0.35).r);
	ALBEDO = vec3(0.045, 0.065, 0.14) * (0.92 + 0.16 * grain) * (1.0 - 0.3 * wash);
	ALPHA = amount * max(smoothstep(-0.12, 0.04, way.y), whole);
}
"""

## A moon or a cloud: a card turned to the camera.
const MOON_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 1.0;
uniform float white = 1.0;
uniform float speck = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.1;
	float ragged = (texture(noise, p * 0.8).r - 0.5) * 0.035;
	float far = length(p) + ragged;
	float seas = smoothstep(0.42, 0.7, texture(noise, p * 0.45 + 0.3).r);
	float rim = smoothstep(0.88, 0.99, far);
	vec3 color = vec3(0.82, 0.81, 0.73) * (1.0 - 0.3 * seas - 0.22 * rim);
	float there = 1.0 - smoothstep(0.985, 1.0, far);
	// Someone sits up there, on its upper left.
	float sitter = step(0.5, speck) * (1.0 - smoothstep(0.13, 0.17, length(p - vec2(-0.6, -0.86))));
	ALBEDO = mix(color * white, vec3(0.03, 0.035, 0.06), sitter);
	ALPHA = max(there, sitter) * amount;
}
"""

const CLOUD_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
uniform float amount = 1.0;
uniform float seed = 0.0;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
			INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.0);
	float torn = (texture(noise, UV * vec2(1.3, 0.7) + seed).r - 0.5) * 0.9;
	float body = 1.0 - smoothstep(0.55, 1.0, length(p * vec2(1.0, 2.6)) + torn);
	float brush = smoothstep(0.3, 0.7, texture(noise, UV * vec2(0.8, 1.6) + seed).r);
	// Faint: a dark one would blink as the camera runs past it.
	ALBEDO = mix(vec3(0.2, 0.23, 0.34), vec3(0.11, 0.14, 0.24), brush);
	ALPHA = body * amount * 0.55;
}
"""

## One still cloud to each picture of the way up: across and up from the tip.
const PLACES: Array[Vector2] = [Vector2(1.6, -1.6), Vector2(-2.0, 0.4), Vector2(1.9, 1.7)]
## Ticks for the night to lift if the scene is skipped.
const LIFT: float = 45.0
const SMALL: float = 0.032

var _sky := MeshInstance3D.new()
var _moon: MeshInstance3D
var _small: MeshInstance3D
var _clouds: Array[MeshInstance3D] = []
var _staff := MeshInstance3D.new()
var _night: float = 0.0
## The night as the scene was last drawn, to lift from.
var _left_at: float = 0.0
## Which of the scene's pictures was last drawn.
var _shot: int = 0


func _init() -> void:
	var dome := SphereMesh.new()
	dome.radius = 44.0
	dome.height = 88.0
	_sky.mesh = dome
	_sky.material_override = _paint(SKY_CODE, -3)
	add_child(_sky)
	_moon = _card(MOON_CODE, -2, Vector2.ONE * Scene.MOON_RADIUS * 2.1)
	_small = _card(MOON_CODE, -2, Vector2.ONE)
	(_small.material_override as ShaderMaterial).set_shader_parameter("speck", 1.0)
	for i: int in PLACES.size():
		var cloud: MeshInstance3D = _card(CLOUD_CODE, -1, Vector2(6.0 + i, 3.0))
		(cloud.material_override as ShaderMaterial).set_shader_parameter("seed", 0.31 * i)
		_clouds.append(cloud)
	var rod := CylinderMesh.new()
	rod.top_radius = 1.0
	rod.bottom_radius = 1.0
	rod.height = 1.0
	rod.radial_segments = 14
	rod.rings = 1
	_staff.mesh = rod
	# Stands in for the column of stone of Five Finger Mountain.
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.23, 0.24, 0.25)
	stone.roughness = 0.9
	_staff.material_override = stone
	add_child(_staff)
	_hide()


static func _paint(code: String, priority: int) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = priority
	paint.set_shader_parameter("noise", Textures.noise())
	return paint


func _card(code: String, priority: int, size: Vector2) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = _paint(code, priority)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func _tune(node: MeshInstance3D, name: String, value: float) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter(name, value)


## Once each drawn frame. mine says the winner is the one whose scene this is,
## and since how many ticks ago it was over, or -1 while it plays or before it.
func draw(view: Node3D, state: Dictionary, blend: float, mine: bool, since: float,
		white: float, _values: Dictionary) -> void:
	_hide()
	if not mine:
		_night = 0.0
		_left_at = 0.0
		return
	var camera: Camera3D = view.camera()
	var small: float = 0.0
	if Line.playing(state):
		var rules: Dictionary = view.rules()
		var t: float = Line.time(state, rules, blend)
		# Night comes with the cut to the first picture of the way up.
		_night = float(t >= float(Scene.CLOUDS)) - smoothstep(float(Scene.DAWN), float(Scene.END), t)
		_left_at = _night
		small = smoothstep(float(Scene.DAWN), float(Scene.END), t)
		_scene(view, state, rules, t, white)
	elif since >= 0.0:
		_night = _left_at * (1.0 - smoothstep(0.0, LIFT, since))
		small = 1.0 - _night
	else:
		return
	if _night > 0.001:
		_sky.visible = true
		_sky.position = camera.position
		_tune(_sky, "amount", _night)
		_tune(_sky, "whole", 1.0 if camera.position.y > 100.0 else 0.0)
	if small > 0.001:
		_hang(camera, small, white)


## A value the picture was last drawn with.
func night() -> float:
	return _night


func small_moon() -> MeshInstance3D:
	return _small


# Where the sky is in the picture, whichever way the camera has come to look.
func _hang(camera: Camera3D, amount: float, white: float) -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size.max(Vector2.ONE)
	var far: float = 40.0
	_small.position = camera.project_position(size * Vector2(0.8, 0.22), far)
	_small.scale = Vector3.ONE * far * SMALL * 2.0
	_small.visible = true
	_tune(_small, "amount", amount * 0.85)
	_tune(_small, "white", white)


func _scene(view: Node3D, state: Dictionary, rules: Dictionary, t: float, white: float) -> void:
	_cut(view, t)
	var spots: Dictionary = Scene.places(state, rules)
	var heights: Array[float] = []
	for i: int in 2:
		heights.append(float(rules.fighters[state.fighters[i].who].height) / Units.METER)
	if t >= float(Scene.MOON) and t < float(Scene.GROUND):
		_moon.position = Scene.moon(t, spots)
		_moon.visible = true
		_tune(_moon, "white", white)
	if t >= float(Scene.CLOUDS) and t < float(Scene.MOON):
		var seen: int = Scene.still(t)
		_clouds[seen].position = Scene.WAY_UP + (spots.way as Vector3) * PLACES[seen].x \
				+ Vector3.UP * PLACES[seen].y - (spots.side as Vector3)
		_clouds[seen].visible = true
	var span: Array = Scene.staff(t, state, rules, heights)
	if not span.is_empty():
		_span(span[0], span[1], span[2])


# At each cut a body may be somewhere else: hair and cloth must not swing there.
func _cut(view: Node3D, t: float) -> void:
	var shot: int = 0
	if t >= float(Scene.GROUND):
		shot = Scene.STILLS + 2
	elif t >= float(Scene.MOON):
		shot = Scene.STILLS + 1
	elif t >= float(Scene.CLOUDS):
		shot = Scene.still(t) + 1
	if shot == _shot:
		return
	_shot = shot
	for i: int in 2:
		var model: Node3D = view.model(i)
		if model != null:
			model.get("cloth").call("reset")


func _span(from: Vector3, to: Vector3, radius: float) -> void:
	var along: Vector3 = to - from
	var long: float = maxf(along.length(), 0.01)
	var up: Vector3 = along / long
	var side: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	_staff.transform = Transform3D(Basis(side * radius, up * long, side.cross(up) * radius),
			from + along * 0.5)
	_staff.visible = true


func clear() -> void:
	_night = 0.0
	_left_at = 0.0
	_shot = 0
	_hide()


func _hide() -> void:
	for node: Node in get_children():
		(node as Node3D).visible = false


## Draws all of it once, so that the scene does not stop to build a shader.
func warm(at: Vector3) -> void:
	for node: Node in get_children():
		(node as Node3D).visible = true
		(node as Node3D).position = at
	_small.scale = Vector3.ONE * 0.1


func rest() -> void:
	_hide()
