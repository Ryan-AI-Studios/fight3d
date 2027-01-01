# A calm arena so the fighters and their effects stand out: ink-wash ridges in a
# morning mist, a stone court light in the middle, three kinds of light, and glow
# that only effects reach. Dark robes stand off the light court by brightness,
# pale fur off it by warmth.
extends Node3D

const Meshes := preload("res://view/effects/meshes.gd")
const Textures := preload("res://view/effects/textures.gd")
const Look := preload("res://view/effects/look.gd")
const BackLight := preload("res://view/effects/arena_light.gd")

const SKY := preload("res://view/effects/shaders/sky.gdshader")
const FLOOR := preload("res://view/effects/shaders/floor.gdshader")
const STONE := preload("res://view/effects/shaders/stone.gdshader")
## Lit surfaces stay below this; only effect colors pass it.
const GLOW_THRESHOLD: float = 1.15
## Marker stones round the rim.
const MARKS: int = 16
## The share of their first brightness that the floor and the low mist are given:
## a luminance of about 0.09. Every dark shadow and robe that slides over
## something brighter is a step large enough to count as flashing.
const COURT_LIGHT: float = 0.8
## The mist's color as light, for the sky and for what fades into it.
const MIST := Vector3(0.105, 0.113, 0.124) * COURT_LIGHT
## How much of the sun a shadow takes away: not all, for the same reason. A busy
## match sits close to the flash limit: after a change run tests/flash_match.gd
## again, for each of its seeds.
const SHADOW: float = 0.665
## The share of its brightness the picture keeps with reduced flash, see calm.
const CALM_PICTURE: float = 0.905

var environment: Environment
var sun: DirectionalLight3D
## A soft light from beside the camera, for finished models only, so that whoever
## stands with their back to the sun is still seen.
var fill: DirectionalLight3D
var _stone: ShaderMaterial
var back: BackLight
var _quality: int = Look.Quality.HIGH

## The render layer of what the fill lights.
const MODEL_LAYER: int = 2
## The fill's strength looking with the sun and against it.
const FILL_LEAST: float = 0.06
const FILL_MOST: float = 0.6
## Edge smoothing at each effect quality, low first.
const SMOOTHING: Array[Viewport.MSAA] = [
	Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]


func build(radius: float = 9.0) -> void:
	environment = Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY
	sky_material.set_shader_parameter("noise", Textures.noise())
	sky_material.set_shader_parameter("mist_color", MIST)
	sky_material.set_shader_parameter("light", COURT_LIGHT)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	environment.ambient_light_energy = 0.35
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
	sun.rotation = Vector3(-0.65, 0.7, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.92)
	sun.light_energy = 1.15
	sun.shadow_blur = 2.0
	sun.shadow_enabled = true
	sun.shadow_opacity = SHADOW
	sun.directional_shadow_max_distance = 30.0
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.6
	add_child(sun)
	fill = DirectionalLight3D.new()
	fill.light_color = Color(0.92, 0.95, 1.0)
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
	_stone = stone
	stone.shader = FLOOR
	stone.set_shader_parameter("noise", Textures.noise())
	stone.set_shader_parameter("radius", radius)
	stone.set_shader_parameter("light", COURT_LIGHT)
	_add(disc, stone, Vector3(0.0, -0.15, 0.0))
	back.build(stone, MODEL_LAYER)
	var rim := TorusMesh.new()
	# The inner edge is the wall: nobody's body passes it.
	rim.inner_radius = radius
	rim.outer_radius = radius + 0.22
	# Rim and stones fade into the mist the farther off they are, so that they
	# are never the hardest contrast behind a fighter.
	var dark := ShaderMaterial.new()
	dark.shader = STONE
	dark.set_shader_parameter("mist_color", MIST)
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


## The 3D picture a little calmer as a whole with the reduced-flash setting: at
## this brightness every step of light is about a fifth smaller, so that one near
## the flash line falls under it wherever it is. The HUD is drawn over it and
## stays. Adjustments are a switch in the tonemap pass: nothing new is built.
static func calm(world: Environment, on: bool) -> void:
	world.adjustment_enabled = on
	world.adjustment_brightness = CALM_PICTURE if on else 1.0


## Turns the fill to the side the camera sees.
func face(camera: Transform3D) -> void:
	back.face(camera, sun.basis)
	var ahead: Vector3 = -camera.basis.z
	fill.rotation = Vector3(-0.35, atan2(-ahead.x, -ahead.z) - 0.5, 0.0)
	var with_sun: float = Vector2(ahead.x, ahead.z).normalized().dot(
			Vector2(-sun.basis.z.x, -sun.basis.z.z).normalized())
	fill.light_energy = lerpf(FILL_MOST, FILL_LEAST, clampf(with_sun * 0.5 + 0.5, 0.0, 1.0))


## The floor brought back towards bare stone, without its pool of light, by 0 to
## 1: for the Final Stroke, where the torn paper is the one bright thing.
func hush(amount: float) -> void:
	_stone.set_shader_parameter("bare", amount)


## Medium smooths edges its own way, and would build its pipelines at the first
## press of F3 in a match: a few frames of it while loading build them.
func warm_up() -> void:
	if not is_inside_tree():
		return
	var viewport: Viewport = get_viewport()
	var tree: SceneTree = get_tree()
	viewport.msaa_3d = SMOOTHING[Look.Quality.MEDIUM]
	for frame: int in 3:
		await tree.process_frame
	# F3 may have been pressed meanwhile.
	viewport.msaa_3d = SMOOTHING[_quality]


func set_quality(level: int) -> void:
	_quality = level
	if is_inside_tree():
		get_viewport().msaa_3d = SMOOTHING[level]
	for i: int in 7:
		environment.set_glow_level(i, 1.0 if (Look.GLOW_LEVELS[level] as Array).has(i) else 0.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level == Look.Quality.LOW \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
