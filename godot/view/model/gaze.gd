# The two eye bones: they look at the opponent's head, only so far, and come to
# rest when the face says so. A head's art may give its own turns for a resting
# expression, as {expression: {bone: [x, y, z] in degrees}}.
extends RefCounted

## The furthest an eye turns, in degrees: up or down, and to a side.
const UP_DOWN: float = 8.0
const SIDE: float = 12.0
## Degrees an eye turns in one tick at the most.
const RATE: float = 1.5
## Expressions in which the eyes do not follow anyone, and how shut counts.
const RESTING: Array[String] = ["dazed", "pain"]
const SHUT: float = 0.8
const EYES: Array[String] = ["LeftEye", "RightEye"]
## What a shader that draws the eyeballs calls each eye's turn. One that shades
## them by the lid must know how far they have turned, or the shade turns along.
const TOLD: Array[String] = ["eye_turn_left", "eye_turn_right"]

var turns: Dictionary = {}
## Each eye's turn now: x up or down, y to the side, z roll, in degrees.
var now: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _time: float = -1.0
var _paint: Array[ShaderMaterial] = []


## Whether head and eyes rest unturned: the turns are written as if they did.
static func square(skeleton: Skeleton3D) -> bool:
	for name: String in ["Head"] + EYES:
		var bone: int = skeleton.find_bone(name)
		if bone >= 0 and not skeleton.get_bone_global_rest(bone).basis.orthonormalized() \
				.is_equal_approx(Basis.IDENTITY):
			return false
	return true


## The art's own turns, and whatever eyes the fighter's meshes wear.
func fit(art: Dictionary, skeleton: Skeleton3D) -> void:
	turns = art.face.get("gaze", {})
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for surface: int in mesh.mesh.get_surface_count():
			paint(mesh.get_surface_override_material(surface))
	if not square(skeleton):
		push_error("The eyes are turned as if head and eyes rested unturned: %s" % art.folder)


## A material one of this fighter's meshes wears, told each turn if it asks.
func paint(material: ShaderMaterial) -> void:
	if material == null or material.shader == null:
		return
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		if uniform.name == TOLD[0] and not _paint.has(material):
			_paint.append(material)


## target is in the skeleton's own space; time is in ticks.
func look(skeleton: Skeleton3D, target: Vector3, expression: String, lids: float,
		time: float) -> void:
	var step: float = INF if _time < 0.0 or time < _time - 1.0 else maxf(time - _time, 0.0) * RATE
	_time = time
	for i: int in 2:
		var bone: int = skeleton.find_bone(EYES[i])
		if bone < 0:
			continue
		var wanted := Vector3.ZERO
		if turns.has(expression) and (turns[expression] as Dictionary).has(EYES[i]):
			var given: Array = turns[expression][EYES[i]]
			wanted = Vector3(given[0], given[1], given[2])
		elif not RESTING.has(expression) and lids < SHUT:
			wanted = _toward(skeleton, bone, target)
		now[i] = now[i].move_toward(wanted, step)
		skeleton.set_bone_pose_rotation(bone,
				Quaternion.from_euler(now[i] * (PI / 180.0)))
		for material: ShaderMaterial in _paint:
			material.set_shader_parameter(TOLD[i], now[i])


# The turn that faces a point, held to the limits. A point behind is not looked at.
func _toward(skeleton: Skeleton3D, bone: int, target: Vector3) -> Vector3:
	var head: int = skeleton.get_bone_parent(bone)
	var frame: Basis = (skeleton.get_bone_global_pose(head).basis
			* skeleton.get_bone_global_rest(head).basis.inverse()).orthonormalized()
	var from: Vector3 = skeleton.get_bone_global_pose(head) * skeleton.get_bone_rest(bone).origin
	var way: Vector3 = frame.inverse() * (target - from)
	if way.z <= 0.0:
		return Vector3.ZERO
	var up: float = rad_to_deg(atan2(way.y, Vector2(way.x, way.z).length()))
	var aside: float = rad_to_deg(atan2(way.x, way.z))
	return Vector3(clampf(-up, -UP_DOWN, UP_DOWN), clampf(aside, -SIDE, SIDE), 0.0)
