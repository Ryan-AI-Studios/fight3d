# The move loader works out stun and refuses anything it does not understand.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const MoveLoader := preload("res://data/move_loader.gd")
const CombatSchema := preload("res://data/combat_schema.gd")
const StanceLoader := preload("res://data/stance_loader.gd")

var _combat: Dictionary


func run(t: Check) -> void:
	_combat = Loader.load_rules().rules.combat
	_stun(t)
	_refusals(t)
	_combat_refusals(t)


static func _move(changes: Dictionary = {}) -> Dictionary:
	var move: Dictionary = {"name": "A", "input": "H", "kind": "horizontal", "start": 14, "live": 3,
			"rest": 17, "height": "high", "reach_cm": 175, "cover": 65, "damage": 50,
			"on_block": -4, "on_hit": 6}
	move.merge(changes, true)
	return move


func _read(moves: Array, easy: Array = []) -> Dictionary:
	return MoveLoader.read_text(JSON.stringify({"moves": moves, "easy_combo": easy}), "m", _combat)


func _stun(t: Check) -> void:
	var read: Dictionary = _read([_move()])
	t.equal(read.error, "", "a plain move loads")
	var a: Dictionary = read.moves["A"]
	t.equal([a.hit_stun, a.block_stun, a.total], [25, 15, 33], "stun is advantage + live - 1 + rest")
	t.equal([a.reach, a.cover, a.travel], [17500, 740, 1500], "centimeters and degrees become units")
	t.equal(_read([_move({"travel_cm": 90})]).moves["A"].travel, 9000, "a move may set its travel")
	t.equal(_read([_move({"on_hit": "push_back"})]).moves["A"].hit_stun, 23, "a push is worth 4")


func _refusals(t: Check) -> void:
	var missing: Dictionary = _move()
	missing.erase("rest")
	# [moves, part of the message]
	for case: Array in [
			[[missing], "missing field \"rest\""],
			[[_move({"name": ""})], "a move needs a name"],
			[[_move({"name": "   "})], "a move needs a name"],
			[[_move({"hieght": 1})], "unknown field \"hieght\""],
			[[_move({"start": "14"})], "field \"start\" must be int"],
			[[_move({"start": 0})], "start must be at least 1"],
			[[_move({"live": 0})], "live must be at least 1"],
			[[_move({"rest": -1})], "rest must not be negative"],
			[[_move({"cost": 4})], "costs more than a full bar"],
			[[_move({"on_block": -30})], "block advantage leaves no stun"],
			[[_move({"on_hit": -30})], "hit advantage leaves no stun"],
			[[_move({"on_hit": "explode"})], "on_hit must be"],
			[[_move({"kind": "stab"})], "unknown kind"],
			[[_move({"height": "top"})], "unknown height"],
			[[_move({"input": "sideways H"})], "unknown input"],
			[[_move({"input": "toward"})], "names no button"],
			[[_move({"scene_ticks": 0, "scene_leaves": "lying"})], "for a move with a scene"],
			[[_move({"scene_leaves": "lying"})], "for a move with a scene"],
			[[_move({"scene_ticks": 30, "scene_leaves": "sitting"})], "for a move with a scene"],
			[[_move(), _move()], "two moves are called A"],
			[[_move(), _move({"name": "B"})], "two moves use the input H"],
			[[_move({"follow": ["Nobody"]})], "follows into no move"],
			[[_move({"follow": ["B"]}), _move({"name": "B", "input": "V"})], "needs the input"],
			[[_move({"name": "B", "input": "H H"})], "nothing follows into B"],
			[[_move({"rest": 3, "on_block": 0, "follow": ["B"]}), _move({"name": "B", "input": "H H"})],
					"ends before its follow-up window"],
			[[_move({"rhythm": "", "rhythm_ticks": 3, "rhythm_early": 3})], "rhythm names a move"],
			[[_move({"follow": ["B", "B"], "rhythm": "B", "rhythm_ticks": 3, "rhythm_early": 3}),
					_move({"name": "B", "input": "H H"})], "two follow-ups on one button"],
			[[_move({"grows": -1})], "grows must be 0 or 1"],
			[[_move({"keeps_perch": 2})], "keeps_perch must be 0 or 1"]]:
		var error: String = _read(case[0]).error
		t.ok(case[1] in error, "wanted \"%s\", got \"%s\"" % [case[1], error])
	var other: Dictionary = {"perch": {"input": "K", "enter_ticks": 14, "up_from": 10,
			"stay_ticks": 150, "hop_ticks": 10}}
	t.ok("input must be away K" in StanceLoader.read(other, {}, {}), "Perch has one way in")
	t.ok("easy_combo names no move" in _read([_move()], ["Z"]).error, "a combo of unknown moves")
	t.ok("exactly the lists" in MoveLoader.read_text("{\"moves\": []}", "m", _combat).error,
			"both lists are needed")
	t.ok("file not found" in MoveLoader.load_file("res://data/moves/nobody.json", _combat).error,
			"a fighter without moves is refused")


func _combat_refusals(t: Check) -> void:
	t.equal(CombatSchema.check(_combat), "", "the combat numbers are possible")
	for case: Array in [["fall_ticks", 0], ["gravity", 0], ["air_hit_gravity", 0], ["stagger_push", -1],
			["combo_percent", [100]], ["combo_percent", [1, 2, 3, 4, -1]]]:
		var bad: Dictionary = _combat.duplicate(true)
		bad[case[0]] = case[1]
		t.ok(case[0] in CombatSchema.check(bad), "%s is refused" % [case])
