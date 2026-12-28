# The mesh of the Ultimate's peak and its paint: one rock with five uneven
# ridges bent like the fingers of a hand, torn underneath, painted as ink on
# paper. Its foot is at its own origin, the ridges spread along its x.
extends MeshInstance3D

const MountainScene := preload("res://view/energy/mountain_scene.gd")

## Each ridge, a finger of the hand: where it is (x, z), how high, and how wide
## along x and z.
const RIDGES: Array = [[-1.75, 0.3, 1.45, 0.42, 0.7], [-1.04, -0.1, 2.35, 0.43, 0.8],
		[-0.32, -0.05, 2.95, 0.46, 0.84], [0.45, -0.18, 2.3, 0.43, 0.78],
		[1.3, 0.3, 1.7, 0.45, 0.66]]
const OUT := Vector2(2.2, 1.2)
## How far the tops curl back, which they do away from who looks, and how far
## they lean over to one side.
const CURL: float = 0.5
const BEND: float = 0.35
const RINGS: int = 20
const UNDER: int = 9
const AROUND: int = 56
## Where he sits, above the mesh's foot.
const SEAT := Vector3(0.07, MountainScene.SEAT, -0.05 - CURL)

## The dark brush line round it: a swollen black shell, seen from inside.
const LINE: String = """
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;
void vertex() {
	// By position alone, so that the faces of the shell do not part.
	vec3 out_of = normalize(vec3(VERTEX.x * 0.6, max(VERTEX.y - 0.7, -0.7), VERTEX.z));
	VERTEX += out_of * (0.04 + 0.035 * sin(VERTEX.x * 9.0 + VERTEX.y * 7.0 + VERTEX.z * 11.0));
	// Pushed back along the sight line, so that only the outer line shows and
	// none crosses the rock.
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.xyz *= 1.09;
	POSITION = PROJECTION_MATRIX * seen;
}
void fragment() { ALBEDO = vec3(0.006, 0.008, 0.01); }
"""

const CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 paper : source_color = vec3(0.78, 0.77, 0.72);
uniform float glow = 1.0;
// 1 once it stands on the floor, where mist lies round its foot.
uniform float grounded = 0.0;
varying vec3 at;
varying vec3 way;
float hash(vec3 p) { return fract(sin(dot(p, vec3(17.1, 113.5, 241.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() { at = VERTEX; way = NORMAL; }
void fragment() {
	float high = clamp(at.y / 2.7, 0.0, 1.0);
	// Washes: pale low down, dark at the crests, lit a little from one side.
	float tone = mix(0.2, 0.055, high) * (0.55 + 0.7 * clamp(dot(way, normalize(vec3(-0.5, 0.6, 0.6))), 0.0, 1.0));
	tone *= 0.8 + 0.4 * noise(at * 2.3);
	// Brush strokes running down.
	float stroke = noise(vec3(at.x * 11.0, at.y * 1.3 + at.x * 0.6, at.z * 11.0));
	tone *= 1.0 - 0.7 * smoothstep(0.56, 0.72, stroke);
	tone += 0.09 * smoothstep(0.7, 0.86, noise(vec3(at.x * 19.0, at.y * 2.0, at.z * 19.0) + 5.0));
	// A dark, uneven line round the outline.
	float rim = 1.0 - abs(dot(NORMAL, VIEW)) + (noise(at * 5.0) - 0.5) * 0.45;
	tone = mix(tone, 0.012, smoothstep(0.58, 0.74, rim));
	// The ridges grow out of the rock beneath: no edge where the two meet.
	float torn = 1.0 - smoothstep(-0.45, 0.55, at.y + (noise(at * 3.0) - 0.5) * 0.6);
	tone = mix(tone, (0.03 + 0.09 * smoothstep(0.4, 0.8, noise(at * 4.5))) * (0.6 + 0.5 * noise(at * 11.0)), torn);
	vec3 color = mix(vec3(tone * 0.97, tone, tone * 1.02), vec3(tone * 1.15, tone, tone * 0.82), torn);
	// Mist at its foot.
	float mist = (1.0 - smoothstep(0.05, 0.75, at.y + (noise(at * 2.0) - 0.5) * 0.7))
			* smoothstep(-0.12, 0.12, at.y);
	color = mix(color, paper * 0.75, mist * mix(0.12, 0.65, grounded));
	// Jade in a few deep cracks.
	float vein = abs(noise(at * vec3(2.2, 0.9, 2.2) + 11.0) - 0.5);
	float crack = (1.0 - smoothstep(0.022, 0.04, vein)) * smoothstep(0.54, 0.62, noise(at * 1.1 + 4.0))
			* smoothstep(0.6, 1.0, at.y);
	ALBEDO = mix(color, vec3(0.06, 0.6, 0.4) * glow, crack);
}
"""


func _init() -> void:
	mesh = _rock()
	var shader := Shader.new()
	shader.code = CODE
	var paint := ShaderMaterial.new()
	paint.shader = shader
	var line := Shader.new()
	line.code = LINE
	var pen := ShaderMaterial.new()
	pen.shader = line
	paint.next_pass = pen
	material_override = paint


static func _noise() -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	return noise


# The top's height over a point of the base: the highest of the ridges over a
# low mound, a little broken, and flat where he sits.
static func _height(x: float, z: float, edge: float, noise: FastNoiseLite) -> float:
	var high: float = 0.4 * (1.0 - edge * edge)
	for ridge: Array in RIDGES:
		var away: float = Vector2((x - float(ridge[0])) / float(ridge[3]),
				(z - float(ridge[1])) / float(ridge[4])).length()
		if away < 1.0:
			# Full to near its blunt tip, then a steep flank: notches between.
			high = maxf(high, float(ridge[2]) * pow(1.0 - pow(away, 1.5), 0.85))
	var rough: float = noise.get_noise_3d(x * 2.6, high * 1.6, z * 2.6)
	high += rough * 0.3 * minf(high, 1.0) + absf(noise.get_noise_2d(x * 5.0, z * 5.0)) * 0.08 \
			* (1.0 - edge)
	high = lerpf(high, snappedf(high, 0.3), 0.3)
	return clampf(high * clampf((1.0 - edge) * 9.0, 0.0, 1.0), 0.0, MountainScene.SEAT)


# A point of the top (under false) or of the torn underside, edge 0 at the middle
# and 1 at the rim, which the two share.
static func _point(edge: float, turn: float, under: bool, noise: FastNoiseLite) -> Vector3:
	var jag: float = 1.0 + 0.3 * noise.get_noise_2d(cos(turn) * 2.4, sin(turn) * 2.4) \
			+ 0.14 * noise.get_noise_2d(cos(turn) * 7.0, sin(turn) * 7.0)
	var x: float = cos(turn) * OUT.x * edge * jag
	var z: float = sin(turn) * OUT.y * edge * jag
	var y: float
	if under:
		var deep: float = pow(1.0 - edge * edge, 0.55)
		# Ragged: it hangs deeper in some places than others.
		var rags: float = 0.75 + noise.get_noise_2d(x * 1.5 + 3.0, z * 1.5) * 1.3 \
				+ absf(noise.get_noise_2d(x * 3.5, z * 3.5)) * 0.7
		y = -deep * maxf(rags, 0.3) * 0.8
	else:
		y = _height(x, z, edge, noise)
	# The waist is ragged, lower here and there, and no level brim.
	y -= absf(noise.get_noise_2d(cos(turn) * 3.1 + 9.0, sin(turn) * 3.1)) * 0.9 * edge * edge * edge
	var up: float = clampf(y / MountainScene.SEAT, 0.0, 1.0)
	return Vector3(x * (1.0 - 0.14 * up * up) + BEND * up * up, y, z - CURL * up * up)


static func _rock() -> ArrayMesh:
	var noise: FastNoiseLite = _noise()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for under: bool in [false, true]:
		var rings: int = UNDER if under else RINGS
		for ring: int in rings:
			for i: int in AROUND:
				var corners: Array[Vector3] = []
				for pair: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					corners.append(_point(float(ring + pair[0]) / rings,
							TAU * (i + pair[1]) / AROUND, under, noise))
				for three: Array in [[0, 1, 2], [0, 2, 3]]:
					var a: Vector3 = corners[three[0]]
					var b: Vector3 = corners[three[1]]
					var c: Vector3 = corners[three[2]]
					var out: Vector3 = (b - a).cross(c - a)
					if out.length_squared() < 0.0000001:
						continue
					out = out.normalized()
					# By the grid's winding: an overhanging flank faces down yet
					# is still the top.
					if not under:
						out = -out
					# Clockwise from outside, which the outline's shell goes by.
					if (b - a).cross(c - a).dot(out) > 0.0:
						var swapped: Vector3 = b
						b = c
						c = swapped
					points.append_array([a, b, c])
					normals.append_array([out, out, out])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
