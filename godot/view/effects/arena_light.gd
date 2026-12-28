# The arena's third light and the fighters' contact with the floor. A thin cool
# light from behind draws hair, fur, shoulders and weapons off the background,
# and a soft dark spot lies under whatever of a body is near the floor.
extends DirectionalLight3D

## How far the light stands to one side of straight behind, and above, in radians.
const ASIDE: float = 1.0
const ABOVE: float = 0.55
## Per fighter: both ankles, the hips and the head, each with its spot's radius.
const SPOTS: Array[float] = [0.3, 0.3, 0.5, 0.34]
## A spot fades out as its part rises from the first height to the second.
const NEAR: float = 0.12
const GONE: float = 0.7

var _floor: ShaderMaterial
var _spots := PackedVector4Array()


func build(floor_material: ShaderMaterial, model_layer: int) -> void:
	light_color = Color(0.78, 0.87, 1.0)
	light_energy = 2.8
	# Models only: on the floor it would be a second sun.
	light_cull_mask = 1 << (model_layer - 1)
	shadow_enabled = false
	_floor = floor_material
	_spots.resize(2 * SPOTS.size())
	_floor.set_shader_parameter("spots", _spots)


## Stays behind whatever the camera looks at.
func face(camera: Transform3D) -> void:
	var ahead: Vector3 = -camera.basis.z
	# A light shines down its own -z: toward the camera, from beyond the fighters.
	rotation = Vector3(-ABOVE, atan2(ahead.x, ahead.z) + ASIDE, 0.0)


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
