# A copy of the staff fighter's finished staff, run out to any length and
# thickness by its own shader. make() gives null without his art.
extends MeshInstance3D

const Art := preload("res://view/model/art.gd")

## The radius of the staff as modelled, and its length.
const RADIUS: float = 0.0225
const LONG: float = 1.8

var _paint: ShaderMaterial


static func make() -> MeshInstance3D:
	var found: Dictionary = Art.manifest("shihou")
	if found.is_empty():
		return null
	var scene: Node = (load(found.folder + found.weapon.file) as PackedScene).instantiate()
	var meshes: Array = scene.find_children("*", "MeshInstance3D", true, false)
	var copy: MeshInstance3D = (load("res://view/energy/long_staff.gd") as GDScript).new()
	copy.mesh = ((meshes[0] if not meshes.is_empty() else scene) as MeshInstance3D).mesh
	scene.free()
	copy._paint = Art.materials(found).Staff
	copy.material_override = copy._paint
	copy.visible = false
	return copy


## From end to end in the parent's space. jade is how brightly its cracks show.
func span(from: Vector3, to: Vector3, radius: float, jade: float) -> void:
	var along: Vector3 = to - from
	var long: float = maxf(along.length(), 0.01)
	var up: Vector3 = along / long
	var side: Vector3 = up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var extra: float = maxf(long - LONG, 0.0) * 0.5
	_paint.set_shader_parameter("thick", radius / RADIUS)
	_paint.set_shader_parameter("grow_up", extra)
	_paint.set_shader_parameter("grow_down", extra)
	_paint.set_shader_parameter("energy", jade)
	extra_cull_margin = extra + radius
	transform = Transform3D(Basis(side, up * minf(long / LONG, 1.0), side.cross(up)),
			(from + to) * 0.5)
	visible = true
