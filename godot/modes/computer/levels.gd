# The computer opponent's levels, read from data/computer.json.
extends RefCounted

const JsonInts := preload("res://data/json_ints.gd")

const PATH: String = "res://data/computer.json"
const NAMES: Array[String] = ["easy", "normal", "hard"]
const FIELDS: Array[String] = ["reaction_ticks", "slow_ticks", "defend_percent",
	"right_guard_percent", "sidestep_percent", "punish_percent", "habit_percent",
	"learn_percent", "chain_percent", "jump_percent", "spring_percent", "wait_min", "wait_max", "careful_percent",
	"throw_percent", "break_percent", "deflect_percent", "energy_percent", "final_percent",
	"final_wait", "perch_percent", "long_percent", "step_percent", "echo_percent"]


## Returns {"levels": {name: {field: int}}, "error": ""}.
static func load_all(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _refuse(path + ": file not found")
	var parsed: Dictionary = JsonInts.parse(FileAccess.get_file_as_string(path), path)
	if parsed.error != "":
		return _refuse(parsed.error)
	if typeof(parsed.value) != TYPE_DICTIONARY or parsed.value.size() != NAMES.size():
		return _refuse(path + ": expected the levels " + ", ".join(NAMES))
	for name: String in NAMES:
		var level: Variant = parsed.value.get(name)
		if typeof(level) != TYPE_DICTIONARY or level.size() != FIELDS.size():
			return _refuse("%s: %s needs exactly its %d fields" % [path, name, FIELDS.size()])
		for field: String in FIELDS:
			if typeof(level.get(field)) != TYPE_INT or int(level[field]) < 0:
				return _refuse("%s: %s.%s must be a whole number" % [path, name, field])
		if int(level.wait_max) < int(level.wait_min):
			return _refuse("%s: %s waits backwards" % [path, name])
	return {"levels": parsed.value, "error": ""}


static func of(name: String) -> Dictionary:
	var loaded: Dictionary = load_all()
	if loaded.error != "":
		push_error(loaded.error)
		return {}
	return loaded.levels[name]


static func _refuse(error: String) -> Dictionary:
	return {"levels": {}, "error": error}
