# Thin warm lights from behind, one to each side, which draw hair, fur, shoulders
# and weapons off the background, and the soft dark spot under whatever of a body
# is near the floor.
extends DirectionalLight3D

## How far above level the lights stand, and to each side of straight behind.
const ABOVE: float = 0.45
const ASIDE: float = 0.6
const ENERGY: float = 1.1
## The share left to a light that comes from the sun's side, where the edge is
## lit already and would clip.
const SUNWARD: float = 0.35
## Per fighter: both ankles, the hips and the head, each with its spot's radius.
const SPOTS: Array[float] = [0.3, 0.3, 0.5, 0.34]
## A spot fades out as its part rises from the first height to the second.
const NEAR: float = 0.12
const GONE: float = 0.7

var _floor: ShaderMaterial
var _spots := PackedVector4Array()
## The other side's light; this node is one side's.
var _other := DirectionalLight3D.new()


func build(floor_material: ShaderMaterial, model_layer: int) -> void:
	_other.top_level = true
	add_child(_other)
	for light: DirectionalLight3D in [self, _other]:
		light.light_color = Color(1.0, 0.93, 0.84)
		# Models only: on the floor it would be a second sun.
		light.light_cull_mask = 1 << (model_layer - 1)
		light.shadow_enabled = false
	_floor = floor_material
	_spots.resize(2 * SPOTS.size())
	_floor.set_shader_parameter("spots", _spots)


## Stays behind whatever the camera looks at. sun is the main light's turn.
func face(camera: Transform3D, sun: Basis) -> void:
	var ahead: Vector3 = -camera.basis.z
	var from_sun: Vector2 = Vector2(sun.z.x, sun.z.z).normalized()
	for side: int in 2:
		var light: DirectionalLight3D = self if side == 0 else _other
		# A light shines down its own -z: toward the camera, from beyond the fighters.
		light.rotation = Vector3(-ABOVE, atan2(ahead.x, ahead.z) + (ASIDE if side == 0 else -ASIDE), 0.0)
		var sunward: float = Vector2(light.basis.z.x, light.basis.z.z).normalized().dot(from_sun)
		light.light_energy = ENERGY * lerpf(1.0, SUNWARD, clampf(sunward, 0.0, 1.0))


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
