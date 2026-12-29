# What Up You Go adds to the arena: the night that comes over its sky, the ink
# clouds the staff runs through, the moon, and afterwards the moon left small in
# the day with a speck on its edge.
extends Node3D

const Scene := preload("res://view/final/moon_scene.gd")
const Line := preload("res://view/final/final_scene.gd")
const Textures := preload("res://view/effects/textures.gd")
const InkSky := preload("res://view/energy/mountain_sky.gd")
const Shaders := preload("res://view/final/moon_shaders.gd")
const StoneStaff := preload("res://view/energy/stone_staff.gd")
const Units := preload("res://view/units.gd")

## Two clouds to each picture of the way up, the first behind the staff and the
## second before it: across and up in halves of the frame, and its width in them.
const CLOUDS: Array = [
	[Vector3(-0.5, 0.45, 0.55), Vector3(0.22, -0.6, 0.62)],
	[Vector3(0.42, 0.34, 0.5), Vector3(-0.3, -0.36, 0.58)],
	[Vector3(-0.42, 0.08, 0.55), Vector3(0.36, -0.28, 0.5)],
]
## Ticks for the night to lift if the scene is skipped.
const LIFT: float = 45.0
## The moon left in the day sky, as a card's width in metres at SMALL_FAR.
const SMALL_SIZE: float = 1.25
const SMALL_FAR: float = 40.0
## How brightly the jade in the grown staff's cracks shows.
const JADE: float = 0.12
## Frames of hair and cloth run at a cut.
const SETTLE: int = 12

var _sky := MeshInstance3D.new()
var _moon: MeshInstance3D
var _small: MeshInstance3D
var _clouds: Array[MeshInstance3D] = []
var _staff := StoneStaff.new()
var _night: float = 0.0
## Whether the stars are out: from the second picture of the way up.
var _stars: float = 0.0
## The night as the scene was last drawn, to lift from.
var _left_at: float = 0.0
## Which of the scene's pictures was last drawn.
var _shot: int = 0


func _init() -> void:
	var dome := SphereMesh.new()
	dome.radius = 44.0
	dome.height = 88.0
	_sky.mesh = dome
	_sky.material_override = _paint(Shaders.SKY_CODE, -3)
	add_child(_sky)
	_moon = _card(Shaders.MOON_CODE, -2, Vector2.ONE * Scene.MOON_RADIUS * 2.5)
	_small = _card(Shaders.MOON_CODE, -2, Vector2.ONE * SMALL_SIZE)
	(_small.material_override as ShaderMaterial).set_shader_parameter("speck", 1.0)
	# The mountain's drawing with a finer brush: a pale line, not a heavy one.
	var drawing: String = InkSky.CLOUDS
	for finer: Array in Shaders.FINER:
		drawing = drawing.replace(finer[0], finer[1])
	var code: String = Shaders.CLOUD_CODE.replace("//CLOUDS", drawing)
	for i: int in CLOUDS.size() * 2:
		# The one behind is drawn before the staff's picture, the other after.
		var cloud: MeshInstance3D = _card(code, -1, Vector2(2.0, 1.0))
		_tune(cloud, "shape", i % 3)
		_tune(cloud, "mirrored", -1.0 if i % 2 == 1 else 1.0)
		_clouds.append(cloud)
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


static func _tune(node: MeshInstance3D, name: String, value: Variant) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter(name, value)


## Once each drawn frame. mine says the winner is the one whose scene this is,
## and since how many ticks ago it was over, or -1 while it plays or before it.
func draw(view: Node3D, state: Dictionary, blend: float, mine: bool, since: float,
		white: float, _values: Dictionary) -> void:
	_hide()
	# Whatever is drawn but the scene, the next one starts from its first picture.
	if not (mine and Line.playing(state)):
		_shot = 0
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
		_stars = float(t >= float(Scene.CLOUDS) and (t >= float(Scene.MOON) or Scene.still(t) > 0))
		small = smoothstep(float(Scene.DAWN), float(Scene.END), t)
		_scene(view, state, rules, t, white)
	elif since >= 0.0:
		_night = _left_at * (1.0 - smoothstep(0.0, LIFT, since))
		small = 1.0 - _night
	else:
		_night = 0.0
		_left_at = 0.0
		return
	if _night > 0.001:
		_sky.visible = true
		_sky.position = camera.position
		_tune(_sky, "amount", _night)
		_tune(_sky, "whole", 1.0 if camera.position.y > 100.0 else 0.0)
		_tune(_sky, "stars", _stars)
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
	_small.position = camera.project_position(size * Vector2(0.8, 0.22), SMALL_FAR)
	_small.visible = true
	_tune(_small, "amount", amount * 0.85)
	_tune(_small, "white", white)


func _scene(view: Node3D, state: Dictionary, rules: Dictionary, t: float, white: float) -> void:
	_cut(view, t, Scene.Line.striker(state))
	var spots: Dictionary = Scene.places(state, rules)
	var heights: Array[float] = []
	for i: int in 2:
		heights.append(float(rules.fighters[state.fighters[i].who].height) / Units.METER)
	if t >= float(Scene.MOON) and t < float(Scene.GROUND):
		_moon.position = Scene.moon(t, spots)
		_moon.visible = true
		_tune(_moon, "white", white)
	if t >= float(Scene.CLOUDS) and t < float(Scene.MOON):
		_cloud(Scene.still(t), spots)
	var span: Array = Scene.staff(t, state, rules, heights)
	if not span.is_empty():
		# Thick, it is the column of stone he leans on; the jade comes as it thins.
		_staff.span(span[0], span[1], span[2], JADE, false, smoothstep(0.03, 0.2, float(span[2])))


func _cloud(still: int, spots: Dictionary) -> void:
	var side: Vector3 = spots.side
	var frame: Vector2 = Scene.half(Scene.STILL_FAR[still])
	for n: int in 2:
		var at: Vector3 = CLOUDS[still][n]
		var cloud: MeshInstance3D = _clouds[still * 2 + n]
		# Its face to the camera, as wide as its share of the frame.
		cloud.transform = Transform3D(Basis.looking_at(-side).scaled(Vector3.ONE * at.z * frame.x),
				Scene.still_aim(still, spots) + Scene.right(spots) * at.x * frame.x
				+ Vector3.UP * at.y * frame.y + side * (-1.0 if n == 0 else 1.0))
		cloud.visible = true


# At each cut to another place a body is somewhere else: hair and cloth start
# again there, and are run on until they hang. Only for the one in the new
# picture, to keep the frame short: the beaten one by night, then the winner.
func _cut(view: Node3D, t: float, winner: int) -> void:
	var shot: int = 0
	if t >= float(Scene.GROUND):
		shot = 3
	elif t >= float(Scene.MOON):
		shot = 2
	elif t >= float(Scene.CLOUDS):
		shot = 1
	if shot == _shot:
		return
	_shot = shot
	var model: Node3D = view.model(winner if shot == 3 else 1 - winner)
	if model != null:
		# The one by night was put there early and has been falling since.
		if shot != 1:
			model.get("cloth").call("reset")
		for step: int in SETTLE:
			model.call("settle", 1.0 / 60.0)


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
	_staff.span(at, at + Vector3.UP, 0.05, JADE, true)


func rest() -> void:
	_hide()
