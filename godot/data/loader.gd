# Loads the rules once, outside the simulation, and refuses anything unexpected.
extends RefCounted

const JsonInts := preload("res://data/json_ints.gd")

const ARENA: Dictionary = {"radius": TYPE_INT, "start_distance": TYPE_INT}
const FIGHTER: Dictionary = {"name": TYPE_STRING, "height": TYPE_INT}
## Every movement field is a whole number, except the step table.
const MOVEMENT: Array[String] = [
	"body_radius", "duck_height", "max_health", "round_ticks", "step_ticks",
	"step_toward_percent", "step_away_percent", "step_side_percent", "step_redirect_ticks",
	"step_restart_tick", "run_toward_speed", "run_side_speed", "run_away_speed", "turn_rate",
	"view_turn_rate", "takeoff_ticks", "air_ticks", "land_ticks", "jump_peak",
	"jump_toward_speed", "jump_away_speed", "button_buffer_ticks", "directional_window_ticks",
	"sequence_window_ticks", "deflect_guard_ticks", "press_memory_ticks",
]


## Returns {"rules": ..., "error": ""}. names are files in the fighters folder.
static func load_rules(names: Array[String] = ["itsuki", "shihou"],
		folder: String = "res://data") -> Dictionary:
	var movement_schema: Dictionary = {"step_units": TYPE_ARRAY}
	for field: String in MOVEMENT:
		movement_schema[field] = TYPE_INT
	var rules: Dictionary = {"fighters": []}
	var files: Array = [["arena", folder + "/arena.json", ARENA],
			["movement", folder + "/movement.json", movement_schema]]
	for name: String in names:
		files.append(["fighters", folder + "/fighters/%s.json" % name, FIGHTER])
	for entry: Array in files:
		var path: String = entry[1]
		if not FileAccess.file_exists(path):
			return {"rules": {}, "error": path + ": file not found"}
		var read: Dictionary = read_text(FileAccess.get_file_as_string(path), path, entry[2])
		if read.error != "":
			return {"rules": {}, "error": read.error}
		if entry[0] == "fighters":
			(rules.fighters as Array).append(read.value)
		else:
			rules[entry[0]] = read.value
	var error: String = check_movement(rules.movement)
	return {"rules": rules if error == "" else {}, "error": error}


## Parses one file and checks that it has exactly the fields of the schema.
static func read_text(text: String, label: String, schema: Dictionary) -> Dictionary:
	var parsed: Dictionary = JsonInts.parse(text, label)
	if parsed.error != "":
		return parsed
	if typeof(parsed.value) != TYPE_DICTIONARY:
		return {"value": null, "error": label + ": expected an object"}
	var data: Dictionary = parsed.value
	for field: String in data:
		if not schema.has(field):
			return {"value": null, "error": "%s: unknown field \"%s\"" % [label, field]}
	for field: String in schema:
		if not data.has(field):
			return {"value": null, "error": "%s: missing field \"%s\"" % [label, field]}
		if typeof(data[field]) != schema[field]:
			return {"value": null, "error": "%s: field \"%s\" must be %s" % [label, field,
					type_string(schema[field])]}
	return parsed


static func check_movement(movement: Dictionary) -> String:
	var units: Array = movement.step_units
	if units.size() != int(movement.step_ticks):
		return "movement: step_units needs one entry per step tick"
	for unit: Variant in units:
		if typeof(unit) != TYPE_INT:
			return "movement: step_units must hold whole numbers"
	return ""
