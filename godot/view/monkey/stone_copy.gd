# The finished look of the stone copy: the fighter's own meshes a second time, on
# a skeleton of its own, all in one stone, posed after its stand-in as the finished
# fighter is. Cloth, hair and face are left as they were when it appeared.
extends Node3D

const Art := preload("res://view/model/art.gd")
const Rig := preload("res://view/model/rig.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const Helpers := preload("res://view/model/helpers.gd")
const StaffPose := preload("res://view/monkey/model_staff.gd")
const Tail := preload("res://view/monkey/model_tail.gd")
const Stone := preload("res://view/monkey/stone.gdshader")
const Team := preload("res://view/model/team.gd")

## The line round it: Energy, which it is made of. Too dim to bloom.
const JADE_LINE := Color(0.16, 0.58, 0.42)
## The second player's of two alike, to tell them apart, as that one's pale bar.
const BONE_LINE := Color(0.55, 0.52, 0.44)
const LINE_STRENGTH: float = 0.8

## The stone tail lies close: down behind him and round one leg. See tail.gd.
const CURL := Vector3(-0.9, 3.3, 0.5)
## The art's materials whose relief map marks in blue where jade is painted.
const PAINTED_JADE: Array[String] = ["Fur", "HeadFur", "Staff"]

## The upper faces of head and shoulders, from this share of the height up, and
## of the whole staff are lighter by this much: they stand out from the floor and
## move too little to add to the flashing.
const TOP: float = 0.6
const TOP_FROM: float = 0.6

## Bones a piece of rubble comes from, and its size.
const PIECES: Array = [["Head", 0.13], ["Chest", 0.16], ["Spine", 0.13], ["Hips", 0.15],
		["LeftUpperArm", 0.085], ["RightUpperArm", 0.085], ["LeftLowerArm", 0.075],
		["RightLowerArm", 0.075], ["LeftHand", 0.065], ["RightHand", 0.065],
		["LeftUpperLeg", 0.11], ["RightUpperLeg", 0.11], ["LeftLowerLeg", 0.085],
		["RightLowerLeg", 0.085], ["LeftFoot", 0.075], ["RightFoot", 0.075], ["Tail4", 0.065],
		["Tail9", 0.055], ["Tail14", 0.05]]

var skeleton: Skeleton3D
var staff: MeshInstance3D
var tail: Tail
var _retarget: StaffPose
var _stone: Array = []
## The pose it was left in, per bone, and where the staff was then.
var _left: Array[Transform3D] = []
var _left_staff := Transform3D.IDENTITY
var _lines: Array[ShaderMaterial] = []


## For art of a fighter with a staff; height is the fighter's in meters.
func build(art: Dictionary, height: float, number: int = 0, line: Color = JADE_LINE) -> void:
	var holder := Node3D.new()
	holder.transform = Transform3D(Rig.QUARTER.scaled(Vector3.ONE * (height / float(art.height))),
			Vector3.ZERO)
	add_child(holder)
	var stones: Dictionary = _stones(art)
	_stone = stones.values()
	for name: String in stones:
		var material: ShaderMaterial = stones[name]
		material.set_shader_parameter("top", TOP)
		# The staff is lit wherever it is held.
		material.set_shader_parameter("top_from", -10.0 if name == "Staff" else TOP_FROM * height)
	_lines = Team.ring(stones, 2 + number, line)
	for material: ShaderMaterial in _lines:
		material.set_shader_parameter("strength", LINE_STRENGTH)
	for part: Dictionary in art.parts:
		var scene: Node3D = (load(art.folder + part.file) as PackedScene).instantiate()
		var found: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var meshes: Array = found.find_children("*", "MeshInstance3D", true, false)
		for mesh: MeshInstance3D in meshes:
			ModelFighter._paint(mesh, stones)
			mesh.visible = not (part.get("hide", []) as Array).has(String(mesh.name))
		if skeleton == null:
			skeleton = found
			holder.add_child(scene)
		else:
			for mesh: MeshInstance3D in meshes:
				ModelFighter._move(mesh, found, skeleton)
			scene.free()
	var rig := Rig.new(skeleton, height / float(art.height))
	var fingers: Dictionary = {}
	for bone: String in art.fingers:
		var q: Array = art.fingers[bone]
		fingers[bone] = Quaternion(q[0], q[1], q[2], q[3])
	var held: Dictionary = art.weapon
	_retarget = StaffPose.new(rig, height, Art.basis(held.held), fingers, Art.basis(held.held_left))
	_retarget.arms.rise = deg_to_rad(float(art.get("shoulder_rise", 0.0)))
	staff = MeshInstance3D.new()
	staff.mesh = ModelFighter._mesh_of(art, held.file)
	staff.material_override = stones.get("Staff")
	staff.extra_cull_margin = held.get("cull_margin", 0.0)
	add_child(staff)
	if skeleton.find_bone("Tail1") >= 0:
		tail = Tail.new(rig)
	ModelFighter._light(self)


# One stone, under the names of the art's materials, each with that one's own
# cut-out and relief.
static func _stones(art: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for name: String in art.materials:
		var spec: Dictionary = art.materials[name]
		var material := ShaderMaterial.new()
		material.shader = Stone
		for slot: String in ["base_tex", "normal_tex"]:
			if spec.textures.has(slot):
				material.set_shader_parameter(slot, load(art.folder + spec.textures[slot]))
		material.set_shader_parameter("relief", float(spec.textures.has("normal_tex")))
		material.set_shader_parameter("jade_mask", float(name in PAINTED_JADE))
		material.set_shader_parameter("tufts", float(name == "Fur"))
		# No wet shine painted on a stone eye.
		material.set_shader_parameter("detail", 0.0 if name == "Eyes" else 1.0)
		made[name] = material
	return made


## Call once when the copy appears: whatever the pose does not set, cloth, hair
## and face, stays as the fighter's own was just then.
func appear(source: ModelFighter) -> void:
	_retarget.reset()
	for bone: int in mini(skeleton.get_bone_count(), source.skeleton.get_bone_count()):
		skeleton.set_bone_pose(bone, source.skeleton.get_bone_pose(bone))
	for mesh: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var own: Node = source.skeleton.find_child(String(mesh.name), false, false)
		if own is MeshInstance3D:
			for i: int in (mesh as MeshInstance3D).get_blend_shape_count():
				(mesh as MeshInstance3D).set_blend_shape_value(i,
						(own as MeshInstance3D).get_blend_shape_value(i))
	_left.clear()
	for bone: int in skeleton.get_bone_count():
		_left.append(skeleton.get_bone_pose(bone))
	_left_staff = source.staff.transform


## part runs from 0, still as he was when it appeared, to 1, standing as the pose
## has it. Call after follow().
func rise(part: float) -> void:
	if part >= 1.0 or _left.is_empty():
		return
	var weight: float = smoothstep(0.0, 1.0, part)
	for bone: int in _left.size():
		skeleton.set_bone_pose(bone,
				_left[bone].interpolate_with(skeleton.get_bone_pose(bone), weight))
	Helpers.drive(skeleton)
	staff.transform = _left_staff.interpolate_with(staff.transform, weight)


## part runs from 0, whole, to 1, broken away, for as the rubble takes its place.
func crumble(part: float) -> void:
	for material: ShaderMaterial in _stone:
		material.set_shader_parameter("crumble", clampf(part, 0.0, 1.0))
	for material: ShaderMaterial in _lines:
		material.set_shader_parameter("strength", LINE_STRENGTH * clampf(1.0 - part, 0.0, 1.0))


## Where its pieces come from as it breaks, in the world: [place, size in meters].
func pieces() -> Array:
	var found: Array = []
	for piece: Array in PIECES:
		var bone: int = skeleton.find_bone(piece[0])
		if bone >= 0:
			found.append([skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin,
					piece[1]])
	var along: Vector3 = staff.global_basis.y.normalized()
	for at: float in [-0.68, -0.23, 0.23, 0.68]:
		found.append([staff.global_position + along * at, 0.055])
	return found


## Takes the stand-in's last pose, as ModelFighter.follow does.
func follow(joints: Dictionary, fighter: Dictionary, move: Dictionary, time: float,
		chest: Vector3) -> void:
	_retarget.state(fighter.action, float(fighter.action_tick), move, time, time, chest)
	_retarget.apply(joints, -position.y)
	Helpers.drive(skeleton)
	staff.transform = _retarget.staff
	StaffPose.grow(staff, joints.get("grown", 0.0))
	staff.visible = not joints.get("rides", false)
	if tail != null:
		# Drawn afresh every time, so that it never swings.
		tail.reset()
		var curled: Dictionary = joints.duplicate()
		curled.tail = CURL
		tail.settle(curled, 0.0, -position.y)
