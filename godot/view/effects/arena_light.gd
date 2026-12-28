# The arena's light from behind, which draws hair, fur, shoulders and weapons off
# the background, and the soft dark spot under whatever of a body is near the floor.
extends DirectionalLight3D

## How far above level the light stands, in radians.
const ABOVE: float = 0.55
## Per fighter: both ankles, the hips and the head, each with its spot's radius.
const SPOTS: Array[float] = [0.3, 0.3, 0.5, 0.34]
## A spot fades out as its part rises from the first height to the second.
const NEAR: float = 0.12
const GONE: float = 0.7

var _floor: ShaderMaterial
var _spots := PackedVector4Array()
## Every light from behind, this one first, and how far each stands to one side.
var _lights: Array[DirectionalLight3D] = []
var _asides: Array = []


func build(floor_material: ShaderMaterial, model_layer: int, look: Dictionary) -> void:
	_asides = look.back_asides
	for i: int in _asides.size():
		var light: DirectionalLight3D = self if i == 0 else DirectionalLight3D.new()
		light.light_color = look.back_color
		light.light_energy = look.back_energy
		# Models only: on the floor it would be a second sun.
		light.light_cull_mask = 1 << (model_layer - 1)
		light.shadow_enabled = false
		light.visible = float(look.back_energy) > 0.0
		if i > 0:
			light.top_level = true
			add_child(light)
		_lights.append(light)
	_floor = floor_material
	_spots.resize(2 * SPOTS.size())
	_floor.set_shader_parameter("spots", _spots)


## Stays behind whatever the camera looks at.
func face(camera: Transform3D) -> void:
	var ahead: Vector3 = -camera.basis.z
	# A light shines down its own -z: toward the camera, from beyond the fighters.
	for i: int in _lights.size():
		_lights[i].rotation = Vector3(-ABOVE, atan2(ahead.x, ahead.z) + float(_asides[i]), 0.0)


## Lays fighter i's spots under his posed body; joints are his stand-in's.
func ground(i: int, body: Transform3D, joints: Dictionary) -> void:
	var parts: Array[Vector3] = [joints.ankles[0], joints.ankles[1],
			(joints.hips as Transform3D).origin, (joints.head as Transform3D).origin]
	for part: int in parts.size():
		var at: Vector3 = body * parts[part]
		# Across the floor, the radius, and how dark: less the higher the part is.
		_spots[i * SPOTS.size() + part] = Vector4(at.x, at.z, SPOTS[part],
				1.0 - smoothstep(NEAR, GONE, at.y))
	_floor.set_shader_parameter("spots", _spots)
