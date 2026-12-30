# The computer and Perch: Easy hardly climbs, Hard climbs with a reason, and
# Hard brings down one who sits up there.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/computer_kit.gd")
const Scripts := preload("res://tests/script_players.gd")
const Relative := preload("res://modes/relative_words.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Stances := preload("res://modes/computer/stances.gd")

const WINDOWS: int = 200

const ROUNDS: int = 4
## Climbs are few, fewer than one a round on Easy and near five on Hard: over four
## rounds the dice alone could break the check.
const CLIMB_ROUNDS: int = 12

var _climbs: int = 0
var _fell: int = 0
var _sat: int = 0


func run(t: Check) -> void:
	_one_throw(t)
	_hop_first(t)
	var easy: int = _climbed("easy", "H")
	var under: int = _climbed("hard", "H")
	var over: int = _climbed("hard", "V")
	t.ok(easy * 3 <= under, "Easy hardly climbs: %d against Hard's %d" % [easy, under])
	t.ok(under >= over * 2 and under > CLIMB_ROUNDS,
			"Hard climbs from cuts that pass under it: %d, and %d from those that do not" % [under, over])
	for name: String in ["itsuki", "shihou"]:
		_brings_down(name)
		t.ok(_sat > 0 and _fell * 2 >= _sat,
				"Hard's %s brings a perched one down: %d of %d times up" % [name, _fell, _sat])


# A mind whose numbers are these, and Shihou's own stances with it.
func _mind(numbers: Dictionary) -> Mind:
	var names: Array[String] = ["shihou", "itsuki"]
	var level: Dictionary = {"reaction_ticks": 12, "chain_percent": 50, "defend_percent": 50}
	level.merge(numbers, true)
	return Mind.new(Loader.load_rules(names).rules, level, 7, 0)


# A window stays open for some ticks: the dice are thrown once in it, not on
# every tick, or half the windows would become nearly all of them.
func _one_throw(t: Check) -> void:
	for case: Array in [["Stone Poke", "rhythm", 3], ["Root and Branch", "opened", 20]]:
		var mind: Mind = _mind({})
		var stances := Stances.new(mind)
		var move: Dictionary = mind.rules.fighters[0].moves[case[0]]
		var taken: int = 0
		var wavered: int = 0
		for window: int in WINDOWS:
			# Time goes on as in a match, so that no throw can be kept by the tick.
			mind.tick = 100 + window * 100
			mind.me = {"rhythm": 0, "opened": 0, "word": 0, "attack_tick": 30}
			stances.attacking(move, false)
			mind.me[case[1]] = 1
			var first: int = stances.attacking(move, false)
			for i: int in int(case[2]) - 1:
				mind.tick += 1
				mind.me.attack_tick += 1
				wavered += int(stances.attacking(move, false) != first)
			taken += int(first != 0)
		t.ok(wavered == 0 and taken > WINDOWS * 0.35 and taken < WINDOWS * 0.65,
				"%s: %d of %d windows taken, %d changes of mind" % [case[0], taken, WINDOWS, wavered])


# A blow is seen coming as soon as he has sat down, before he has settled on a
# move of his own.
func _hop_first(t: Check) -> void:
	for case: Array in [[100, WINDOWS, WINDOWS], [50, WINDOWS * 0.35, WINDOWS * 0.65]]:
		var mind: Mind = _mind({"defend_percent": case[0]})
		var stances := Stances.new(mind)
		mind.me = {"who": 0, "action": "perch", "action_tick": 40, "perch": 40, "word": 0}
		mind.sight.seen = {"attack": "Ankle Tap", "action": "lie"}
		var hopped: int = 0
		var wavered: int = 0
		for blow: int in WINDOWS:
			stances.reset() if int(case[0]) == 100 else null
			mind.tick = 100 + blow * 100
			mind.sight.serial = blow + 1
			mind.sight.began = mind.tick
			var first: int = stances.perched()
			for i: int in 5:
				mind.tick += 1
				mind.me.action_tick += 1
				mind.me.perch += 1
				wavered += int((stances.perched() == InputWord.GUARD) != (first == InputWord.GUARD))
			hopped += int(first == InputWord.GUARD)
		t.ok(wavered == 0 and hopped >= case[1] and hopped <= case[2],
				"at %d percent: hops at once from %d of %d blows" % [case[0], hopped, WINDOWS])


# Times Shihou climbed against one move repeated.
func _climbed(level: String, input: String) -> int:
	_climbs = 0
	var names: Array[String] = ["shihou", "itsuki"]
	for i: int in CLIMB_ROUNDS:
		var kit := Kit.new(names)
		var move: String = kit.rules.fighters[1].by_input[input]
		kit.play(_counted(kit.computer(level, 40 + i, 0)), Scripts.repeat(kit.rules, 1, move, i * 7))
	return _climbs


func _counted(inner: Callable) -> Callable:
	var was: Array[String] = [""]
	return func(state: Dictionary) -> int:
		var action: String = state.fighters[0].action
		if action == "perch" and was[0] != "perch":
			_climbs += 1
		was[0] = action
		return inner.call(state)


# Shihou climbs whenever he can and only sits; the computer plays against him.
func _brings_down(other: String) -> void:
	_fell = 0
	_sat = 0
	var names: Array[String] = ["shihou", other]
	for i: int in ROUNDS:
		var kit := Kit.new(names)
		kit.play(_sitter(), kit.computer("hard", 90 + i, 1))


func _sitter() -> Callable:
	var was: Array[String] = [""]
	var tick: Array[int] = [0]
	return func(state: Dictionary) -> int:
		var me: Dictionary = state.fighters[0]
		var action: String = me.action
		if action == "perch" and was[0] != "perch":
			_sat += 1
		if action == "fall" and was[0] == "perch":
			_fell += 1
		was[0] = action
		tick[0] += 1
		if action == "perch" or tick[0] % 2 == 0:
			return 0
		return Relative.to_screen(Relative.AWAY | InputWord.KICK, me, state.fighters[1], state.view)
