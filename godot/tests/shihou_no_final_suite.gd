# Shihou has no Final Stroke yet: a match he takes closes with no offer, by his
# Ultimate, by a blow or after an Ultimate that did not take it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Rounds := preload("res://sim/rounds.gd")


func run(t: Check) -> void:
	for who: int in 2:
		var k := _match_point(who)
		_press(k, who, InputWord.ULTIMATE)
		_closes(t, k, who, "by the Ultimate, player %d" % who)
		k = _match_point(who)
		_press(k, who, InputWord.HORIZONTAL)
		_closes(t, k, who, "by a blow, player %d" % who)
		k = _match_point(who)
		k.fighter(1 - who).health = 1000
		_press(k, who, InputWord.ULTIMATE)
		for i: int in 600:
			k.hold(0)
		t.equal([k.state.phase, _offers(k)], [Rounds.FIGHT, 0],
				"the Ultimate alone did not take it, player %d" % who)
		k.fighter(1 - who).health = 1
		k.place(who, -6000 if who == 0 else 6000, 0)
		k.place(1 - who, 6000 if who == 0 else -6000, 0)
		_press(k, who, InputWord.HORIZONTAL)
		_closes(t, k, who, "by the blow after his Ultimate, player %d" % who)


static func _match_point(who: int) -> Kit:
	var names: Array[String] = ["itsuki", "itsuki"]
	names[who] = "shihou"
	var k := Kit.new(names)
	k.reset()
	var short: int = int(k.rules.combat.rounds_to_win) - 1
	k.state.wins = [short, short]
	k.place(0, -6000, 0)
	k.place(1, 6000, 0)
	k.fighter(who).energy = int(k.rules.combat.energy_segments) * int(k.rules.combat.energy_segment)
	k.fighter(1 - who).health = 1
	return k


static func _press(k: Kit, who: int, word: int) -> void:
	k.hold(word if who == 0 else 0, word if who == 1 else 0)


static func _offers(k: Kit) -> int:
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == "final_offer").size()


func _closes(t: Check, k: Kit, who: int, what: String) -> void:
	var offered: bool = false
	for i: int in 900:
		k.hold(0)
		offered = offered or k.state.phase == Rounds.FINISH
	t.equal([offered, _offers(k), k.state.phase, k.state.wins[who]],
			[false, 0, Rounds.OVER, int(k.rules.combat.rounds_to_win)],
			"no offer and the match closes, " + what)
