# Says whether the game would take a folder of its data, for the balance table:
# godot --headless --path godot --script res://data/check_numbers.gd -- FOLDER
extends SceneTree

const Loader := preload("res://data/loader.gd")
const MoveLoader := preload("res://data/move_loader.gd")


func _initialize() -> void:
	var names: Array[String] = ["itsuki", "shihou"]
	var read: Dictionary = Loader.load_rules(names, OS.get_cmdline_user_args()[0])
	var error: String = read.error
	if error == "":
		error = _too_fast(read.rules, names)
	print("Numbers taken" if error == "" else "Numbers refused: " + error)
	quit()


# No strike comes out before a heavy stagger is over, or a combo would never end.
func _too_fast(rules: Dictionary, names: Array[String]) -> String:
	for i: int in names.size():
		for move: Dictionary in (rules.fighters[i].moves as Dictionary).values():
			if move.kind in ["horizontal", "vertical", "kick"] and int(move.start) <= MoveLoader.HEAVY_ADVANTAGE:
				return "%s.json: %s: start is too early, at least %d frames before it hits" % [names[i],
						move.name, MoveLoader.HEAVY_ADVANTAGE]
	return ""
