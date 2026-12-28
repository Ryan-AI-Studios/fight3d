# Loads the rules once, outside the simulation, and refuses anything unexpected.
extends RefCounted

const JsonInts := preload("res://data/json_ints.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const CombatSchema := preload("res://data/combat_schema.gd")

const ARENA: Dictionary = {"radius": TYPE_INT, "start_distance": TYPE_INT}
const FIGHTER: Dictionary = {"name": TYPE_STRING, "height": TYPE_INT}
## Every movement field is a whole number, except the step table.
const MOVEMENT: Array[String] = [
	"body_radius", "duck_height", "max_health", "round_ticks", "step_ticks",
	"step_toward_percent", "step_away_percent", "step_side_percent", "step_redirect_ticks",
	"step_restart_tick", "dash_distance",
	"dash_decide_ticks", "dash_cap", "dash_restart_tick",
	"dash_commit_ticks", "run_toward_speed", "run_side_speed", "run_away_speed", "turn_rate",
	"view_turn_rate", "takeoff_ticks", "air_ticks", "land_ticks", "jump_peak",
	"jump_toward_speed", "jump_away_speed", "second_jump_peak", "button_buffer_ticks", "directional_window_ticks",
	"sequence_window_ticks", "deflect_guard_ticks", "press_memory_ticks",
]


## What another version of the jump sets, each in place of the field above.
const JUMP: Array[String] = ["air_ticks", "jump_peak", "jump_toward_speed", "jump_away_speed",
	"second_jump_peak"]


## Returns {"rules": ..., "error": ""}. names are files in the fighters folder.
static func load_rules(names: Array[String] = ["itsuki", "itsuki"],
		folder: String = "res://data") -> Dictionary:
	var movement_schema: Dictionary = {"step_units": TYPE_ARRAY, "dash_open_units": TYPE_ARRAY,
			"dash_weights": TYPE_ARRAY, "jump_trial": TYPE_ARRAY}
	for field: String in MOVEMENT:
		movement_schema[field] = TYPE_INT
	for name: String in names:
		if not _plain_name(name):
			return {"rules": {}, "error": "bad fighter name \"%s\"" % name}
	var rules: Dictionary = {"fighters": []}
	var files: Array = [["arena", folder + "/arena.json", ARENA],
			["movement", folder + "/movement.json", movement_schema],
			["combat", folder + "/combat.json", CombatSchema.schema()]]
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
	var error: String = CombatSchema.check(rules.combat)
	if error != "":
		return {"rules": {}, "error": error}
	for i: int in names.size():
		var moves: Dictionary = MoveLoader.load_file("%s/moves/%s.json" % [folder, names[i]],
				rules.combat)
		if moves.error != "":
			return {"rules": {}, "error": moves.error}
		moves.erase("error")
		(rules.fighters[i] as Dictionary).merge(moves)
	error = check_rules(rules)
	return {"rules": rules if error == "" else {}, "error": error}


# Letters, digits, dash and underscore only, so a name cannot leave the folder.
static func _plain_name(name: String) -> bool:
	const ALLOWED: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"
	if name.is_empty():
		return false
	for letter: String in name:
		if not ALLOWED.contains(letter):
			return false
	return true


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


## Refuses values no match could be played with. Returns "" or the first one.
static func check_rules(rules: Dictionary) -> String:
	var movement: Dictionary = rules.movement
	for field: String in MOVEMENT:
		var least: int = 0 if field.ends_with("_speed") or field.ends_with("_percent") \
				or field == "second_jump_peak" else 1
		if int(movement[field]) < least:
			return "movement: %s must be at least %d" % [field, least]
	for version: Variant in movement.jump_trial:
		if not version is Dictionary or typeof(version.get("name")) != TYPE_STRING \
				or typeof(version.get("note")) != TYPE_STRING or version.size() != JUMP.size() + 2:
			return "movement: jump_trial must hold a name, a note and %s" % ", ".join(JUMP)
		for field: String in JUMP:
			var least: int = 0 if field == "second_jump_peak" else 1
			if typeof(version.get(field)) != TYPE_INT or int(version[field]) < least:
				return "movement: jump_trial %s must be at least %d" % [field, least]
	var table: String = check_movement(movement)
	if table != "":
		return table
	# A button looks back for a direction, and a sequence further back again.
	if int(movement.press_memory_ticks) < int(movement.directional_window_ticks) \
			+ int(movement.sequence_window_ticks):
		return "movement: press_memory_ticks must cover both direction windows"
	if int(movement.step_restart_tick) > int(movement.step_ticks):
		return "movement: step_restart_tick must fall within the step"
	var arena: Dictionary = rules.arena
	var body: int = movement.body_radius
	if int(arena.radius) < 1:
		return "arena: radius must be at least 1"
	var apart: int = arena.start_distance
	if apart < 2 * body or apart > 2 * (int(arena.radius) - body):
		return "arena: start_distance must leave both bodies apart and inside the arena"
	for fighter: Dictionary in rules.fighters:
		if int(fighter.height) < 1:
			return "%s: height must be at least 1" % fighter.name
	return ""


static func check_movement(movement: Dictionary) -> String:
	var units: Array = movement.step_units
	if units.size() != int(movement.step_ticks):
		return "movement: step_units needs one entry per step tick"
	for unit: Variant in units:
		if typeof(unit) != TYPE_INT or int(unit) < 0:
			return "movement: step_units must hold whole numbers, none negative"
	for name: String in ["dash_open_units", "dash_weights"]:
		for unit: Variant in movement[name]:
			if typeof(unit) != TYPE_INT or int(unit) < 1:
				return "movement: %s must hold whole numbers above zero" % name
	if (movement.dash_open_units as Array).size() <= int(movement.dash_decide_ticks):
		return "movement: dash_open_units must outlast dash_decide_ticks"
	if int(movement.dash_commit_ticks) > (movement.dash_weights as Array).size():
		return "movement: dash_commit_ticks must not outlast the dash"
	if (movement.dash_weights as Array).size() <= int(movement.dash_decide_ticks) \
			or int(movement.dash_restart_tick) > (movement.dash_weights as Array).size():
		return "movement: dash_weights must outlast the deciding and hold the restart"
	return ""
