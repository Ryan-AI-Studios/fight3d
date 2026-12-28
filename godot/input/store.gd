# Saves each player's bindings as JSON. A file that cannot be used is kept aside.
extends RefCounted

const Profile := preload("res://input/profile.gd")
const Upgrade := preload("res://input/upgrade.gd")

const MAX_BYTES: int = 65536


static func path(folder: String, slot: int) -> String:
	return folder.path_join("controls_p%d.json" % (slot + 1))


# Returns an empty message unless the player needs to be told something.
static func load_profile(folder: String, slot: int) -> Dictionary:
	var profile := Profile.new(slot)
	var file_path: String = path(folder, slot)
	if not FileAccess.file_exists(file_path):
		return {"profile": profile, "message": ""}
	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file != null and file.get_length() <= MAX_BYTES:
		# JSON.new().parse reports bad text without printing an engine error.
		var parser := JSON.new()
		if parser.parse(file.get_buffer(file.get_length()).get_string_from_ascii()) == OK:
			var upgraded: Dictionary = Upgrade.add_jump(parser.data, slot, _other_keys(folder, 1 - slot))
			if profile.from_data(upgraded.data):
				# Saved at once, so that the player is told only this once.
				if upgraded.message != "":
					file.close()
					# An older copy of the game cannot read the new file, so it is
					# only replaced once the old one is safe.
					var old: String = file_path + ".before-jump"
					if FileAccess.file_exists(old) or (not DirAccess.dir_exists_absolute(old)
							and DirAccess.copy_absolute(file_path, old) == OK):
						save_profile(folder, profile)
				return {"profile": profile, "message": upgraded.message}
	if file != null:
		file.close()
	var number: int = 1
	while FileAccess.file_exists(file_path + ".bad-%d" % number):
		number += 1
	var kept: String = file_path + ".bad-%d" % number
	var moved: bool = DirAccess.rename_absolute(file_path, kept) == OK
	var note: String = "Player %d's saved controls could not be read, so Standard is in use." % (slot + 1)
	if moved:
		note += " The old file was kept as %s." % kept.get_file()
	return {"profile": Profile.new(slot), "message": note}


# The shared keyboard inputs of the other player: as saved if the file is one
# that would be accepted, and else as Standard would have them. A file from
# before Jump holds no Jump key yet, so only its other keys count.
static func _other_keys(folder: String, slot: int) -> Array:
	var file_path: String = path(folder, slot)
	if FileAccess.file_exists(file_path):
		var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
		if file != null and file.get_length() <= MAX_BYTES:
			var parser := JSON.new()
			if parser.parse(file.get_buffer(file.get_length()).get_string_from_ascii()) == OK:
				var other := Profile.new(slot)
				var upgraded: Dictionary = Upgrade.add_jump(parser.data, slot)
				if other.from_data(upgraded.data):
					return Upgrade.inputs(other.layouts.kb_shared,
							"" if upgraded.message == "" else "jump")
	return Upgrade.inputs(Profile.new(slot).layouts.kb_shared)


# Writes a temporary file first, so a crash cannot leave half a save.
static func save_profile(folder: String, profile: Profile) -> bool:
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	var file_path: String = path(folder, profile.slot)
	var file: FileAccess = FileAccess.open(file_path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var stored: bool = file.store_string(JSON.stringify(profile.to_data(), "\t"))
	# Flush first: a full disk may only show up now.
	file.flush()
	var written: bool = stored and file.get_error() == OK
	file.close()
	if not written:
		DirAccess.remove_absolute(file_path + ".tmp")
		return false
	return DirAccess.rename_absolute(file_path + ".tmp", file_path) == OK
