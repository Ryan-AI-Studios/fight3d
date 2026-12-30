# Every row of both fighters' move lists, performed with the controls the list
# shows: on the keyboard and on a controller, under two presets.
extends RefCounted

const Performer := preload("res://tests/move_list_kit.gd")
const Rows := preload("res://modes/move_rows.gd")
const Words := preload("res://ui/move_words.gd")
const Labels := preload("res://input/labels.gd")
const Sampler := preload("res://input/sampler.gd")
const Events := preload("res://tests/input_events.gd")
const Loader := preload("res://data/loader.gd")
const Check := preload("res://tests/check.gd")

const DEVICES: Array = [Sampler.KEYBOARD, 0]
const PRESETS: Array = ["standard", "arcade"]


func run(t: Check) -> void:
	var folder: String = Events.clean_folder("move_input")
	for fighter: String in ["itsuki", "shihou"]:
		var both: Array[String] = [fighter, fighter]
		var groups: Array = Rows.groups(Loader.load_rules(both).rules.fighters[0])
		for device: int in DEVICES:
			for preset: String in PRESETS:
				var rolls: Array[int] = []
				for group: Dictionary in groups:
					for row: Dictionary in group.rows:
						var rolled: int = _row(t, fighter, preset, device, folder, row, groups)
						if String(row.name).begins_with("Roll"):
							rolls.append(signi(rolled))
				t.ok(rolls.size() == 2 and rolls[0] * rolls[1] == -1,
						"%s %s: the two rolls go opposite ways %s" % [fighter, preset, rolls])


func _row(t: Check, fighter: String, preset: String, device: int, folder: String,
		row: Dictionary, groups: Array) -> int:
	var at: String = "%s %s %s: %s" % [fighter, preset,
			"keys" if device == Sampler.KEYBOARD else "pad", row.name]
	var either: Array = row.either
	if not either.is_empty():
		for action: String in either:
			var held := Performer.new(fighter, preset, device, folder)
			held.perform_held(action)
			t.equal(held.k.fighter(0).long, 1, "%s with %s held" % [at, action])
		return 0
	var did := Performer.new(fighter, preset, device, folder)
	did.perform(row, groups)
	t.ok(did.came_out(row), "%s by \"%s\"" % [at, Words.input(row, did.layout, "xbox")])
	return did.rolled
