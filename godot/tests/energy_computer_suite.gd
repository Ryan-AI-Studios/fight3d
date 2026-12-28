# The computer and the practice dummy with Energy: each level uses it, a beam
# and a wind are answered, and a deflecting dummy sends the wind back.
extends RefCounted

const Kit := preload("res://tests/computer_kit.gd")
const Strikes := preload("res://tests/energy_kit.gd")
const Dummy := preload("res://modes/practice/dummy.gd")
const Check := preload("res://tests/check.gd")

const TRIES: int = 40


func run(t: Check) -> void:
	_uses(t)
	_answers(t, "Horizon", 80000, 40)
	_answers(t, "Loose Wind", 60000, 60)
	_dummy(t)


func _uses(t: Check) -> void:
	for level: String in ["easy", "normal", "hard"]:
		var kit := Kit.new()
		kit.series(level, level, 6)
		var shots: int = 0
		var spent: int = 0
		for used: Dictionary in kit.used:
			shots += int(used.get("Loose Wind", 0))
			spent += int(used.get("Horizon", 0)) + int(used.get("Drawn Breath", 0))
		t.ok(shots > 0 and spent > 0, "%s uses Energy (%d free, %d paid)" % [level, shots, spent])


# Player 1 does nothing but the one move, from far off, at a Hard computer. A
# beam is to be got out of the way of; a guarded wind is an answer too.
func _answers(t: Check, name: String, distance: int, least: int) -> void:
	var untouched: int = 0
	for i: int in TRIES:
		var kit := Kit.new()
		var computer: Callable = kit.computer("hard", i + 1, 1)
		var s := Strikes.new()
		s.start(distance, 300, 0)
		var events: Array = []
		for tick: int in 120:
			var word: int = s.word(name) if tick == 1 else 0
			var before: int = s.k.events.size()
			s.k.hold(word, computer.call(s.k.state))
			events.append_array(s.k.events.slice(before))
		var met: Array = events.filter(
				func(e: Dictionary) -> bool: return e.kind in ["hit", "block"] and e.move == name) \
				if name == "Horizon" else events.filter(
				func(e: Dictionary) -> bool: return e.kind == "hit" and e.who == 0)
		untouched += int(met.is_empty())
	print("%s: untouched %d" % [name, untouched])
	t.ok(untouched * 100 >= TRIES * least, "Hard answers %s (%d of %d)" % [name, untouched, TRIES])


func _dummy(t: Check) -> void:
	for distance: int in [30000, 50000, 80000]:
		var s := Strikes.new()
		var dummy := Dummy.new()
		s.start(distance, 100, 100)
		dummy.use("deflect", s.k.rules)
		s.press("Loose Wind")
		for i: int in 120:
			s.k.hold(0, dummy.word(s.k.state, s.k.rules))
		t.ok(not s.events("shot_deflected").is_empty() and s.events("hit").is_empty(),
				"a deflecting dummy meets the wind from %d" % distance)
