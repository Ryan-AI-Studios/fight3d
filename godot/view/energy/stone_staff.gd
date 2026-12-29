# Plain grey stone run out between two points: the staff grown huge. Its grain
# and its few broad cracks of jade are measured in meters, so that no length or
# thickness stretches them, and its far end has a collar.
extends Node3D

const CODE: String = """
shader_type spatial;
uniform vec3 size = vec3(1.0);
uniform float jade = 0.0;
// How far along the whole column this part's middle is, so that the grain runs
// on across the joints.
uniform float along = 0.0;
uniform float plain = 0.0;
varying vec3 at;
float hash(vec3 p) { return fract(sin(dot(p, vec3(17.1, 113.5, 241.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { at = VERTEX * size + vec3(0.0, along, 0.0); }
void fragment() {
	float broad = noise(at * 2.2);
	float grain = noise(at * 17.0);
	ALBEDO = vec3(0.12, 0.125, 0.128) * (0.45 + broad * 0.95 + grain * 0.35);
	// Two broken lines wandering round and along it.
	float round_it = atan(at.z, at.x);
	float crack = 0.0;
	for (int i = 0; i < 2; i++) {
		float wander = (noise(vec3(at.y * 2.6, float(i) * 9.0, 0.5)) - 0.5) * 9.0
				+ (noise(vec3(at.y * 9.0, float(i) * 5.0, 2.5)) - 0.5) * 2.0 + float(i) * 3.14;
		float off = abs(mod(round_it - wander + 9.4248, 6.2832) - 3.1416);
		crack = max(crack, (1.0 - smoothstep(0.1, 0.22, off))
				* smoothstep(0.4, 0.5, noise(vec3(at.y * 0.8, float(i) * 3.0, 6.5))));
	}
	ALBEDO = mix(ALBEDO, vec3(0.02, 0.2, 0.12), crack);
	EMISSION = vec3(0.1, 0.7, 0.48) * crack * jade;
	if (plain > 0.0) {
		// Seen from near: a fine grain with no square blocks, and hairline cracks.
		float fine = noise(at.zxy * 37.0 + 11.0) * 0.6 + noise(at.yzx * 83.0 + 3.0) * 0.4;
		float wandering = noise(at * 3.1 + noise(at * 11.0) * 0.6);
		float thin = (1.0 - smoothstep(0.004, 0.012, abs(wandering - 0.5)))
				* smoothstep(0.45, 0.6, noise(at * 1.3 + 7.0));
		vec3 stone = vec3(0.12, 0.125, 0.128) * (0.8 + broad * 0.45 + fine * 0.28) * (1.0 - thin * 0.65);
		ALBEDO = mix(ALBEDO, stone, plain);
		EMISSION *= 1.0 - plain;
	}
	ROUGHNESS = 0.9;
}
"""

var _paints: Array[ShaderMaterial] = []
var _shaft: MeshInstance3D
var _collar: MeshInstance3D
var _foot: MeshInstance3D


func _init() -> void:
	var shader := Shader.new()
	shader.code = CODE
	_shaft = _part(shader, 1.0)
	_collar = _part(shader, 1.0)
	# It swells out of the staff over its first hand's breadth.
	_foot = _part(shader, 0.15)
	visible = false


func _part(shader: Shader, bottom: float) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 14
	mesh.rings = 1
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_paints.append(paint)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	add_child(node)
	return node


## From one point to the other in the parent's space, as thick as radius. glow
## lights the cracks. tapered draws its near end coming out of something thin,
## plain turns it to bare stone with thin cracks, for a near view.
func span(from: Vector3, to: Vector3, radius: float, glow: float, tapered: bool = false,
		plain: float = 0.0) -> void:
	var along: Vector3 = to - from
	var long: float = maxf(along.length(), 0.01)
	# With both ends at one place it stands.
	var up: Vector3 = along.normalized() if along.length() > 0.0001 else Vector3.UP
	var side: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	transform = Transform3D(Basis(side, up, side.cross(up)), from)
	var cap: float = minf(radius * 1.4, long * 0.4)
	var neck: float = minf(radius * 1.2, long * 0.3) if tapered else 0.0
	_lay(_foot, radius, 0.0, neck)
	_foot.visible = tapered
	_lay(_shaft, radius, neck, long - cap)
	_lay(_collar, radius * 1.22, long - cap, long)
	for paint: ShaderMaterial in _paints:
		paint.set_shader_parameter("jade", glow)
		paint.set_shader_parameter("plain", plain)
	visible = true


func _lay(node: MeshInstance3D, radius: float, low: float, high: float) -> void:
	var tall: float = maxf(high - low, 0.001)
	node.scale = Vector3(radius, tall, radius)
	node.position = Vector3(0.0, low + tall * 0.5, 0.0)
	(node.material_override as ShaderMaterial).set_shader_parameter("size", node.scale)
	(node.material_override as ShaderMaterial).set_shader_parameter("along", node.position.y)
