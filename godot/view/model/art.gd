# The finished art of a fighter, when a private copy of it is in res://art. The
# public game has none and draws its stand-ins.
extends RefCounted

const ROOT: String = "res://art/fighters/"


## The fighter's description, or {} when there is no art for it.
static func manifest(name: String, root: String = ROOT) -> Dictionary:
	var path: String = root + name + "/fighter.json"
	if not FileAccess.file_exists(path):
		return {}
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not read is Dictionary:
		push_warning("%s cannot be read" % path)
		return {}
	var found: Dictionary = read
	found.folder = root + name + "/"
	if not (found.get("parts") is Array and found.get("weapon") is Dictionary
			and found.get("materials") is Dictionary):
		push_warning("%s is not complete" % path)
		return {}
	if not _shaped(found):
		push_warning("%s is not as it should be" % path)
		return {}
	for file: String in _files(found):
		if not ResourceLoader.exists(found.folder + file):
			push_warning("%s is missing from %s" % [file, found.folder])
			return {}
	return found


# Whether what _files reads is of the kind it expects.
static func _shaped(found: Dictionary) -> bool:
	for part: Variant in found.parts + _carried(found):
		if not (part is Dictionary and _named(part.get("file"))):
			return false
	for spec: Variant in (found.materials as Dictionary).values():
		if not (spec is Dictionary and _named(spec.get("shader"))
				and spec.get("textures", {}) is Dictionary):
			return false
		for file: Variant in (spec.get("textures", {}) as Dictionary).values():
			if not _named(file):
				return false
	return true


static func _named(file: Variant) -> bool:
	return file is String and file != ""


# The weapon, and the scabbard of a fighter who has one.
static func _carried(found: Dictionary) -> Array:
	return [found.weapon] + ([found.scabbard] if found.has("scabbard") else [])


# Every file a fighter's art needs.
static func _files(found: Dictionary) -> Array[String]:
	var files: Array[String] = []
	for part: Dictionary in found.parts + _carried(found):
		files.append(String(part.get("file", "")))
	for spec: Dictionary in (found.materials as Dictionary).values():
		files.append(String(spec.get("shader", "")))
		for file: String in (spec.get("textures", {}) as Dictionary).values():
			files.append(file)
	return files


static func materials(found: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for name: String in found.materials:
		var spec: Dictionary = found.materials[name]
		var material := ShaderMaterial.new()
		material.shader = load(found.folder + spec.shader)
		for slot: String in spec.textures:
			material.set_shader_parameter(slot, load(found.folder + spec.textures[slot]))
		tune(material, spec.get("numbers", {}))
		made[name] = material
	return made


## A shader's settings by name. A list of three is a colour, as the modeller's
## own pictures set it.
static func tune(material: ShaderMaterial, numbers: Dictionary) -> void:
	for slot: String in numbers:
		var value: Variant = numbers[slot]
		if value is Array:
			value = Color(value[0], value[1], value[2])
		material.set_shader_parameter(slot, value)


## Three columns of numbers.
static func basis(columns: Array) -> Basis:
	var made: Array[Vector3] = []
	for column: Array in columns:
		made.append(Vector3(column[0], column[1], column[2]))
	return Basis(made[0], made[1], made[2])
