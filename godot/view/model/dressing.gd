# Puts a fighter's meshes together: their paint, and those of a second file onto
# the first one's skeleton.
extends RefCounted


static func paint(mesh: MeshInstance3D, materials: Dictionary) -> void:
	for surface: int in mesh.mesh.get_surface_count():
		var own: Material = mesh.mesh.surface_get_material(surface)
		if own != null and materials.has(own.resource_name):
			mesh.set_surface_override_material(surface, materials[own.resource_name])


# Puts a mesh from another file of the same fighter on this skeleton. The two files
# do not count their bones alike, and the importer renames a bone that shares its
# name with a mesh. A bone this skeleton lacks gives its part to the one above it.
static func move(mesh: MeshInstance3D, from: Skeleton3D, to: Skeleton3D) -> void:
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
