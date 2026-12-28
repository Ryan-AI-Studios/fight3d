# A finished fighter's model, posed after its stand-in.
extends Node3D

const Art := preload("res://view/model/art.gd")
const Rig := preload("res://view/model/rig.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Weapon := preload("res://view/model/weapon.gd")
const Team := preload("res://view/model/team.gd")
const Arena := preload("res://view/effects/arena_mood.gd")
const Helpers := preload("res://view/model/helpers.gd")
const Scabbard := preload("res://view/model/scabbard.gd")
const Cloth := preload("res://view/model/cloth.gd")
const Face := preload("res://view/model/face.gd")

var rig: Rig
var retarget: Retarget
var weapon: Weapon
var skeleton: Skeleton3D
var cloth: Cloth
var face: Face
var _size: float = 1.0
var _outlines: Array[Array] = []
var _turns: Dictionary = {}


## number is the player, from 0; tinted gives the second of two alike a lighter cloth.
func build(art: Dictionary, height: float, color: Color, number: int = 0,
		tinted: bool = false) -> void:
	var materials: Dictionary = Art.materials(art)
	_outlines = Team.dress(materials, color, number, tinted)
	_size = height / float(art.height)
	_turns = art.scabbard.get("turns_yxz", {})
	var holder := Node3D.new()
	holder.transform = Transform3D(Rig.QUARTER.scaled(Vector3.ONE * _size), Vector3.ZERO)
	add_child(holder)
	for part: Dictionary in art.parts:
		var scene: Node3D = (load(art.folder + part.file) as PackedScene).instantiate()
		var found: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
		var meshes: Array = found.find_children("*", "MeshInstance3D", true, false)
		for mesh: MeshInstance3D in meshes:
			_paint(mesh, materials)
			mesh.visible = not (part.get("hide", []) as Array).has(String(mesh.name))
		if skeleton == null:
			skeleton = found
			holder.add_child(scene)
		else:
			for mesh: MeshInstance3D in meshes:
				_move(mesh, found, skeleton)
			scene.free()
	cloth = Cloth.new(skeleton)
	face = Face.new(skeleton.find_children("*", "MeshInstance3D", true, false),
			materials.get("Skin"), 97.0 * number)
	rig = Rig.new(skeleton, _size)
	var fingers: Dictionary = {}
	for bone: String in art.fingers:
		var q: Array = art.fingers[bone]
		fingers[bone] = Quaternion(q[0], q[1], q[2], q[3])
	retarget = Retarget.new(rig, height, Art.basis(art.weapon.held), fingers)
	weapon = Weapon.new()
	weapon.mesh = _mesh_of(art, art.weapon.file)
	weapon.material_override = materials.Weapon
	add_child(weapon)
	var at := BoneAttachment3D.new()
	at.bone_name = "Scabbard"
	skeleton.add_child(at)
	var sheath := MeshInstance3D.new()
	sheath.mesh = _mesh_of(art, art.scabbard.file)
	sheath.material_override = materials.Weapon
	sheath.basis = Art.basis(art.scabbard.held)
	at.add_child(sheath)
	_light(self)


## Takes the stand-in's last pose. Set this node where the stand-in is first.
## move is the attack being made, or {}.
func follow(joints: Dictionary, fighter: Dictionary, move: Dictionary, time: float,
		attack_time: float, chest: Vector3 = Vector3.INF) -> void:
	retarget.state(fighter.action, float(fighter.action_tick), move, time, attack_time, chest)
	retarget.apply(joints, -position.y)
	Scabbard.turn(skeleton, _turns, Scabbard.pose_of(fighter, move))
	Helpers.drive(skeleton)
	weapon.lie(retarget.grip, retarget.point, retarget.blade_edge)
	face.show(Face.expression_of(fighter.action, move, attack_time), time)


## Forgets how the last round left the hands and the cloth.
func reset() -> void:
	retarget.reset()
	cloth.reset()


## Switches the outline, which shows only while the fighter uses Energy.
func outline(on: bool) -> void:
	Team.outline(_outlines, on)


# After the frame's pose is set.
func _process(delta: float) -> void:
	cloth.update(delta, 0.0)


static func _mesh_of(art: Dictionary, file: String) -> Mesh:
	var scene: Node = (load(art.folder + file) as PackedScene).instantiate()
	var found: Array = scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = ((found[0] if not found.is_empty() else scene) as MeshInstance3D).mesh
	scene.free()
	return mesh


static func _light(node: Node) -> void:
	for mesh: Node in node.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).set_layer_mask_value(Arena.MODEL_LAYER, true)


static func _paint(mesh: MeshInstance3D, materials: Dictionary) -> void:
	for surface: int in mesh.mesh.get_surface_count():
		var own: Material = mesh.mesh.surface_get_material(surface)
		if own != null and materials.has(own.resource_name):
			mesh.set_surface_override_material(surface, materials[own.resource_name])


# Puts a mesh from another file of the same fighter on this skeleton. The two
# files do not count their bones alike, and the importer renames a bone that
# shares its name with a mesh. A bone this skeleton lacks gives its part to the
# nearest one above it.
static func _move(mesh: MeshInstance3D, from: Skeleton3D, to: Skeleton3D) -> void:
	var skin: Skin = mesh.skin.duplicate()
	for bind: int in skin.get_bind_count():
		var named: String = String(skin.get_bind_name(bind))
		var bone: int = from.find_bone(named) if named != "" else skin.get_bind_bone(bind)
		var found: int = -1
		while found < 0 and bone >= 0:
			var name: String = from.get_bone_name(bone)
			found = to.find_bone(name)
			if found < 0:
				found = to.find_bone(name.trim_suffix("_2"))
			bone = from.get_bone_parent(bone)
		found = maxi(found, 0)
		skin.set_bind_name(bind, to.get_bone_name(found))
		# The mesh stays where it was modelled, whatever the bone's rest.
		skin.set_bind_pose(bind, to.get_bone_global_rest(found).affine_inverse())
	mesh.owner = null
	mesh.get_parent().remove_child(mesh)
	mesh.skin = skin
	to.add_child(mesh)
	mesh.skeleton = NodePath("..")
