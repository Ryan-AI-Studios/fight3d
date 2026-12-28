# A calm arena so the fighters and their effects stand out: ink-wash sky and
# ridges, haze, a stone court, three lights, and glow that only effects reach.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Look := preload("res://view/effects/look.gd")
const BackLight := preload("res://view/effects/arena_light.gd")
const Looks := preload("res://view/effects/arena_looks.gd")

const SKY := preload("res://view/effects/shaders/sky.gdshader")
const FLOOR := preload("res://view/effects/shaders/floor.gdshader")
## Lit surfaces stay below this; only effect colors pass it.
const GLOW_THRESHOLD: float = 1.15
## Marker stones round the rim.
const MARKS: int = 16

var environment: Environment
var sun: DirectionalLight3D
## A soft light from beside the camera, for finished models only, so that whoever
## stands with their back to the sun is still seen.
var fill: DirectionalLight3D
var back: BackLight

## The render layer of what the fill lights.
const MODEL_LAYER: int = 2
var _look: Dictionary = {}


func build(radius: float = 9.0) -> void:
	_look = Looks.now()
	environment = Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY
	sky_material.set_shader_parameter("noise", Textures.noise())
	sky_material.set_shader_parameter("light", _look.sky_light)
	sky_material.set_shader_parameter("mist_color", _look.mist_color)
	sky_material.set_shader_parameter("mist", _look.mist)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = _look.ambient_color
	environment.ambient_light_energy = _look.ambient_energy
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	# Linear keeps a saturated signature color saturated; white is only ever
	# what an effect paints white.
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color(0.15, 0.15, 0.17)
	environment.fog_depth_begin = 9.0
	environment.fog_depth_end = 34.0
	environment.fog_sky_affect = 0.0
	environment.glow_enabled = true
	environment.glow_hdr_threshold = GLOW_THRESHOLD
	environment.glow_hdr_scale = 1.2
	environment.glow_bloom = 0.0
	environment.glow_intensity = 0.42
	environment.glow_strength = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	var turn: Vector2 = _look.sun_turn
	sun.rotation = Vector3(turn.x, turn.y, 0.0)
	sun.light_color = _look.sun_color
	sun.light_energy = _look.sun_energy
	sun.shadow_blur = _look.sun_blur
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.6
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.light_color = _look.fill_color
	fill.light_cull_mask = 1 << (MODEL_LAYER - 1)
	fill.shadow_enabled = false
	add_child(fill)
	back = BackLight.new()
	add_child(back)
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.3
	disc.radial_segments = 96
	var stone := ShaderMaterial.new()
	stone.shader = FLOOR
	stone.set_shader_parameter("noise", Textures.noise())
	stone.set_shader_parameter("radius", radius)
	stone.set_shader_parameter("center", _look.floor_center)
	stone.set_shader_parameter("edge", _look.floor_edge)
	stone.set_shader_parameter("spot_dark", _look.floor_spots)
	_add(disc, stone, Vector3(0.0, -0.15, 0.0))
	back.build(stone, MODEL_LAYER, _look)
	var rim := TorusMesh.new()
	# The inner edge is the wall: nobody's body passes it.
	rim.inner_radius = radius
	rim.outer_radius = radius + 0.22
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.15, 0.15)
	dark.roughness = 1.0
	_add(rim, dark, Vector3(0.0, 0.04, 0.0))
	# Low stones outside the wall give the eye something to judge turning by.
	var stone_block := BoxMesh.new()
	stone_block.size = Vector3(0.22, 0.5, 0.5)
	for i: int in MARKS:
		var angle: float = TAU * float(i) / float(MARKS)
		var mark := MeshInstance3D.new()
		mark.mesh = stone_block
		mark.material_override = dark
		mark.position = Vector3(cos(angle), 0.0, sin(angle)) * (radius + 0.36) + Vector3.UP * 0.25
		mark.rotation.y = -angle
		add_child(mark)
	set_quality(Look.Quality.HIGH)


func _add(mesh: Mesh, material: Material, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	add_child(node)


## Turns the fill to the side the camera sees.
func face(camera: Transform3D) -> void:
	back.face(camera)
	var ahead: Vector3 = -camera.basis.z
	fill.rotation = Vector3(-0.35, atan2(-ahead.x, -ahead.z) - 0.5, 0.0)
	var with_sun: float = Vector2(ahead.x, ahead.z).normalized().dot(
			Vector2(-sun.basis.z.x, -sun.basis.z.z).normalized())
	fill.light_energy = lerpf(_look.fill_most, _look.fill_least, clampf(with_sun * 0.5 + 0.5, 0.0, 1.0))


func set_quality(level: int) -> void:
	for i: int in 7:
		environment.set_glow_level(i, 1.0 if (Look.GLOW_LEVELS[level] as Array).has(i) else 0.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level == Look.Quality.LOW \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
