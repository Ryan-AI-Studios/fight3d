# The computer and Perch: Easy hardly climbs, Hard climbs with a reason, and
# Hard brings down one who sits up there.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/computer_kit.gd")
const Scripts := preload("res://tests/script_players.gd")
const Relative := preload("res://modes/relative_words.gd")
const InputWord := preload("res://sim/input_word.gd")

const ROUNDS: int = 4

var _climbs: int = 0
var _fell: int = 0
var _sat: int = 0


func run(t: Check) -> void:
	var easy: int = _climbed("easy", "H")
	var under: int = _climbed("hard", "H")
	var over: int = _climbed("hard", "V")
	t.ok(easy * 3 <= under, "Easy hardly climbs: %d against Hard's %d" % [easy, under])
	t.ok(under >= over * 2 and under > ROUNDS,
			"Hard climbs from cuts that pass under it: %d, and %d from those that do not" % [under, over])
	for name: String in ["itsuki", "shihou"]:
		_brings_down(name)
		t.ok(_sat > 0 and _fell * 2 >= _sat,
				"Hard's %s brings a perched one down: %d of %d times up" % [name, _fell, _sat])


# Times Shihou climbed against one move repeated.
func _climbed(level: String, input: String) -> int:
	_climbs = 0
	var names: Array[String] = ["shihou", "itsuki"]
	for i: int in ROUNDS:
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
