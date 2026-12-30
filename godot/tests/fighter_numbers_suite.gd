# Each fighter's own health and percentages: the limits, the whole numbers they
# become before the fight, the one rounding of damage and time up by share.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const FighterNumbers := preload("res://data/fighter_numbers.gd")
const Combo := preload("res://sim/combo.gd")
const Energy := preload("res://sim/energy.gd")
const Rounds := preload("res://sim/rounds.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Movement := preload("res://sim/movement.gd")
const Match := preload("res://sim/match.gd")
const Replay := preload("res://session/replay.gd")


func run(t: Check) -> void:
	_speeds(t)
	_limits(t)
	_damage(t)
	_health(t)
	_nothing(t)
	_replay(t)


# A replay holds only for the numbers it was recorded with.
func _replay(t: Check) -> void:
	var file: String = "user://fighter_numbers.replay"
	var rules: Dictionary = _both({})
	t.ok(rules.fighters[0].movement != null and rules.fighters[1].movement != null,
			"both fighters carry their own movement")
	t.equal(Replay.save(file, rules, Match.new_state(rules), []), "", "saves")
	t.equal(Replay.load_file(file, rules).error, "", "and loads with the same numbers")
	for field: String in FighterNumbers.schema():
		t.ok("different game data" in Replay.load_file(file, _both({field: 101})).error,
				"a replay is refused after a change of " + field)
	DirAccess.remove_absolute(file)


# Itsuki against Shihou, with these numbers for player 2's fighter.
func _both(numbers: Dictionary) -> Dictionary:
	var names: Array[String] = ["itsuki", "shihou"]
	var rules: Dictionary = Loader.load_rules(names).rules
	(rules.fighters[1] as Dictionary).merge(numbers, true)
	FighterNumbers.apply(rules)
	return rules


# The rules with these numbers for player 1's fighter.
func _with(numbers: Dictionary) -> Dictionary:
	var rules: Dictionary = Loader.load_rules().rules
	(rules.fighters[0] as Dictionary).merge(numbers, true)
	return {"rules": rules, "error": FighterNumbers.apply(rules)}


func _speeds(t: Check) -> void:
	var shared: Dictionary = Loader.load_rules().rules.movement
	var plain: Dictionary = _with({}).rules.fighters[0].movement
	for field: String in shared:
		t.equal(plain[field], shared[field], "at 100 percent %s is the shared number" % field)
	var changed: Dictionary = _with({"walk_percent": 85, "dash_percent": 120, "run_percent": 50,
			"jump_height_percent": 200, "jump_length_percent": 101}).rules
	var mine: Dictionary = changed.fighters[0].movement
	# 1000, 900 and 100 at 85 percent; 850 at 120; 867 halved and 567 halved go up.
	t.equal([mine.step_units[0], mine.step_units[4], mine.step_units[15]], [850, 765, 85], "walk")
	t.equal([mine.dash_distance, mine.dash_open_units[0], mine.dash_cap], [16800, 1020, 1500], "dash")
	t.equal([mine.run_toward_speed, mine.run_side_speed, mine.run_away_speed], [434, 275, 284], "run")
	t.equal([mine.jump_peak, mine.jump_toward_speed, mine.jump_away_speed], [22000, 505, 404], "jump")
	t.equal(changed.fighters[1].movement.step_units[0], 1000, "the other keeps his own")
	t.equal(changed.movement.step_units[0], 1000, "and the shared numbers stay")
	t.equal(Movement.jump_height(mine, 12), 22000, "the jump goes that high")


func _limits(t: Check) -> void:
	for field: String in FighterNumbers.schema():
		if field == "health":
			continue
		for value: int in [49, 201]:
			t.ok(field in _with({field: value}).error, "%s of %d is refused" % [field, value])
		for value: int in [50, 200]:
			t.equal(_with({field: value}).error, "", "%s of %d is taken" % [field, value])
	for health: int in [0, 99, 5001, 4000000000]:
		t.equal(_with({"health": health}).error, "Itsuki: health must be from 100 to 5000",
				"%d health is refused" % health)
	for health: int in [100, 5000]:
		t.equal(_with({"health": health}).error, "", "%d health is taken" % health)


func _damage(t: Check) -> void:
	var combat: Dictionary = Loader.load_rules().rules.combat
	var deal: Callable = func(base: int, counter: bool, power: int, hits: int) -> int:
		var target: Dictionary = {"health": 1000, "combo_hits": hits, "combo_damage": 0,
				"combo_energy": 0}
		return Combo.deal(target, combat, base, counter, power)
	t.equal(deal.call(75, false, 100, 0), 75, "100 percent changes nothing")
	t.equal(deal.call(75, false, 120, 0), 90, "120 percent")
	# 55 x 1.2 x 0.7 x 1.1 is 50.8: rounded once, not at each step (which gives 51 too
	# high or low by the order), and 45 x 1.2 x 0.9 x 0.5 is 24.3.
	t.equal(deal.call(55, true, 110, 2), 51, "all three, rounded once")
	t.equal(deal.call(45, true, 50, 1), 24, "and downward")
	t.equal(deal.call(1, false, 50, 4), 1, "a hit that does damage never does none")
	var target: Dictionary = {"health": 1000, "combo_hits": 0, "combo_damage": 320, "combo_energy": 0}
	t.equal(Combo.deal(target, combat, 100, false, 200), 13, "the limit counts what is really taken")
	var guarded: Dictionary = {"health": 1000}
	Energy.chip(guarded, combat, 100, 150)
	t.equal(guarded.health, 985, "chip takes the percentage too")


# A percentage set to nothing on purpose gives nothing, not the least of one.
func _nothing(t: Check) -> void:
	var combat: Dictionary = Loader.load_rules().rules.combat
	for field: String in ["combo_percent", "counter_damage_percent", "energy_chip_percent"]:
		combat[field] = [0] if field == "combo_percent" else 0
		var target: Dictionary = {"health": 1000, "combo_hits": 0, "combo_damage": 0, "combo_energy": 0}
		if field == "energy_chip_percent":
			Energy.chip(target, combat, 100, 100)
		else:
			Combo.deal(target, combat, 100, field == "counter_damage_percent", 100)
		t.equal(target.health, 1000, "%s of nothing takes no health" % field)
		combat[field] = [100] if field == "combo_percent" else 100


func _health(t: Check) -> void:
	var rules: Dictionary = _with({"health": 500}).rules
	var state: Dictionary = Kit.Match.new_state(rules)
	t.equal([state.fighters[0].health, state.fighters[1].health], [500, 1000], "each starts whole")
	state.clock = 0
	for case: Array in [[500, 1000, Rounds.BOTH, "both whole: level"],
			[400, 800, Rounds.BOTH, "the same share: level"],
			[450, 800, 0, "more of his own, with fewer points"],
			[250, 600, 1, "less of his own"]]:
		state.fighters[0].health = case[0]
		state.fighters[1].health = case[1]
		t.equal(Rounds._decided(state, rules), case[2], case[3])
