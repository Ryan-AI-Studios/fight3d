# Says whether the game would take a folder of its data, for the balance table:
# godot --headless --path godot --script res://data/check_numbers.gd -- FOLDER
extends SceneTree

const Loader := preload("res://data/loader.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const CombatSchema := preload("res://data/combat_schema.gd")
const JsonInts := preload("res://data/json_ints.gd")


func _initialize() -> void:
	var names: Array[String] = ["itsuki", "shihou"]
	var folder: String = OS.get_cmdline_user_args()[0]
	var read: Dictionary = Loader.load_rules(names, folder)
	var errors: Array[String] = _each_move(folder, names)
	# The loader stops at its first: that one is said only if no move says it.
	var first: String = read.error
	if first != "" and not errors.any(func(error: String) -> bool: return first.ends_with(error)):
		errors.push_front(first)
	for error: String in errors:
		print("Numbers refused: " + error)
	if errors.is_empty():
		print("Numbers taken")
	quit()


# Every move's own fault, so that all of them are said at once: what the loader
# refuses in one move by itself, and a strike too fast. No strike comes out
# before a heavy stagger is over, or a combo would never end.
func _each_move(folder: String, names: Array[String]) -> Array[String]:
	var errors: Array[String] = []
	var combat: Dictionary = Loader.read_text(FileAccess.get_file_as_string(folder + "/combat.json"),
			"combat.json", CombatSchema.schema())
	if combat.error != "" or CombatSchema.check(combat.value) != "":
		return errors
	for name: String in names:
		var label: String = "moves/%s.json" % name
		var parsed: Dictionary = JsonInts.parse(FileAccess.get_file_as_string(folder + "/" + label), label)
		if parsed.error != "" or not parsed.value is Dictionary or not parsed.value.get("moves") is Array:
			continue
		for entry: Variant in parsed.value.moves:
			var read: Dictionary = MoveLoader._move(entry, label, combat.value)
			if read.error != "":
				errors.append(read.error)
			elif read.move.kind in ["horizontal", "vertical", "kick"] \
					and int(read.move.start) <= MoveLoader.HEAVY_ADVANTAGE:
				errors.append("%s: %s: too fast a strike, \"frames before it hits\" must be %d or more" % [
						label, read.move.name, MoveLoader.HEAVY_ADVANTAGE])
	return errors
