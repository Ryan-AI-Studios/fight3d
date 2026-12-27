# The loader turns whole decimals into integers and refuses everything else.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")


func run(t: Check) -> void:
	var loaded: Dictionary = Loader.load_rules()
	t.equal(loaded.error, "", "the game data loads")
	var rules: Dictionary = loaded.rules
	t.equal([rules.arena.radius, rules.arena.start_distance], [90000, 30000], "arena")
	t.equal(rules.fighters.map(func(f: Dictionary) -> String: return f.name), ["Itsuki", "Shihou"],
			"fighters")
	t.equal([rules.fighters[0].height, rules.fighters[1].height], [17500, 15500], "heights")
	t.equal(typeof(rules.movement.step_units[0]), TYPE_INT, "integers inside lists")

	var good: Dictionary = Loader.read_text("{\"name\": \"A\", \"height\": 5.0}", "f", Loader.FIGHTER)
	t.equal([good.error, good.value.height], ["", 5], "a whole decimal becomes an integer")
	# [text, part of the message]
	for case: Array in [
			["{\"name\": \"A\", \"height\": 5.5}", "f.height: 5.5 is not a whole number"],
			["{\"name\": \"A\", \"height\": 1e300}", "not a whole number"],
			["{\"name\": \"A\"}", "missing field \"height\""],
			["{\"name\": \"A\", \"height\": 5, \"hieght\": 5}", "unknown field \"hieght\""],
			["{\"name\": \"A\", \"height\": \"5\"}", "field \"height\" must be int"],
			["{\"name\": \"A\", \"height\": true}", "field \"height\" must be int"],
			["[1]", "expected an object"],
			["{\"name\": ", "f: line"]]:
		var error: String = Loader.read_text(case[0], "f", Loader.FIGHTER).error
		t.ok(case[1] in error, "%s gave \"%s\"" % [case[0], error])
	t.ok("file not found" in Loader.load_rules(["nobody"]).error, "a missing file is named")
	var movement: Dictionary = rules.movement.duplicate(true)
	movement.step_units.pop_back()
	t.ok("one entry per step tick" in Loader.check_movement(movement), "short step table")
