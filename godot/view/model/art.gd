# The finished art of a fighter, when a private copy of it is in res://art. The
# public game has none and draws its stand-ins.
extends RefCounted

const ROOT: String = "res://art/fighters/"


## The fighter's description, or {} when there is no art for it.
static func manifest(name: String) -> Dictionary:
	var path: String = ROOT + name + "/fighter.json"
	if not FileAccess.file_exists(path):
		return {}
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not read is Dictionary:
		push_warning("%s cannot be read" % path)
		return {}
	var found: Dictionary = read
	found.folder = ROOT + name + "/"
	for part: Dictionary in found.parts + [found.weapon, found.scabbard]:
		if not ResourceLoader.exists(found.folder + part.file):
			push_warning("%s is missing from %s" % [part.file, found.folder])
			return {}
	return found


static func materials(found: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for name: String in found.materials:
		var spec: Dictionary = found.materials[name]
		var material := ShaderMaterial.new()
		material.shader = load(found.folder + spec.shader)
		for slot: String in spec.textures:
			material.set_shader_parameter(slot, load(found.folder + spec.textures[slot]))
		for slot: String in spec.numbers:
			material.set_shader_parameter(slot, spec.numbers[slot])
		made[name] = material
	return made


## Three columns of numbers.
static func basis(columns: Array) -> Basis:
	var made: Array[Vector3] = []
	for column: Array in columns:
		made.append(Vector3(column[0], column[1], column[2]))
	return Basis(made[0], made[1], made[2])
