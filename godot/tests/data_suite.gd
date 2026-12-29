# The loader turns whole decimals into integers and refuses everything else.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")


func run(t: Check) -> void:
	var loaded: Dictionary = Loader.load_rules()
	t.equal(loaded.error, "", "the game data loads")
	var rules: Dictionary = loaded.rules
	t.equal([rules.arena.radius, rules.arena.start_distance], [90000, 30000], "arena")
	t.equal(rules.fighters.map(func(f: Dictionary) -> String: return f.name), ["Itsuki", "Itsuki"],
			"fighters")
	t.equal([rules.fighters[0].height, rules.fighters[1].height], [17500, 17500], "heights")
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
	var other: Dictionary = Loader.load_rules(["itsuki", "shihou"])
	t.equal(other.error, "", "both fighters load")
	t.equal([other.rules.fighters[1].name, other.rules.fighters[1].moves.size(),
			other.rules.fighters[1].height], ["Shihou", 31, 15500], "Shihou has his moves, stances and Energy")
	t.ok(not other.rules.fighters[0].has("not_yet"), "Itsuki lacks none")
	_impossible(t, rules)
	_strict(t)


func _impossible(t: Check, rules: Dictionary) -> void:
	t.equal(Loader.check_rules(rules), "", "the game data is possible")
	# [part, field, value]
	for case: Array in [["arena", "radius", 0], ["arena", "start_distance", -1],
			["arena", "start_distance", 173001], ["arena", "start_distance", 6999],
			["movement", "body_radius", 0], ["movement", "duck_height", -1],
			["movement", "step_ticks", 0], ["movement", "air_ticks", 0],
			["movement", "round_ticks", -1], ["movement", "step_restart_tick", 0],
			["movement", "step_restart_tick", 17], ["movement", "press_memory_ticks", 17],
			["movement", "run_toward_speed", -1], ["movement", "dash_commit_ticks", 19],
			["fighters", "height", 0]]:
		var bad: Dictionary = rules.duplicate(true)
		var part: Dictionary = bad.fighters[1] if case[0] == "fighters" else bad[case[0]]
		part[case[1]] = case[2]
		if case[1] == "step_ticks":
			part.step_units = []
		var error: String = Loader.check_rules(bad)
		t.ok(case[1] in error, "%s gave \"%s\"" % [case, error])


func _strict(t: Check) -> void:
	t.ok(not Check.same(5.0, 5) and not Check.same([5.0], [5]) and not Check.same({"a": [5.0]}, {"a": [5]}),
			"a decimal never counts as the whole number")
	t.ok(Check.same({"a": [5]}, {"a": [5]}), "equal whole numbers do")
	t.ok(not Check.same({"a": 5}, {&"a": 5}), "a String key is not a StringName key")
	for name: String in ["../arena", "a b", "", "itsuki/x", "a.b"]:
		var error: String = Loader.load_rules([name]).error
		t.ok("fighter name" in error, "name \"%s\" gave \"%s\"" % [name, error])
