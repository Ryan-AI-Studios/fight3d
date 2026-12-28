# The levels are ordered, and no one thing done over and over beats the better
# ones. Few rounds with fixed seeds; measure_computer.gd plays many.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/computer_kit.gd")
const Scripts := preload("res://tests/script_players.gd")

## A plain cut of each kind, a low and a running one.
const REPEATED: Array[String] = ["H", "V", "K", "down V", "run K"]


func run(t: Check) -> void:
	_league(t, "hard", "easy", 8)
	_league(t, "normal", "easy", 6)
	_league(t, "hard", "normal", 5)
	_scripts(t)


# wanted rounds of ten must go to the stronger level, which plays both sides.
func _league(t: Check, strong: String, weak: String, wanted: int) -> void:
	var first := Kit.new()
	var second := Kit.new()
	first.series(strong, weak, 5, 100)
	second.series(weak, strong, 5, 200)
	var won: int = first.wins[0] + second.wins[1]
	t.ok(won >= wanted, "%s beats %s: %d of 10" % [strong, weak, won])
	for kit: Kit in [first, second]:
		t.ok(kit.quiet < 600, "no ten seconds without a hit: %d ticks" % kit.quiet)
		t.ok(maxi(kit.idle[0], kit.idle[1]) <= 150,
				"no one stands still for long: %s ticks" % str(kit.idle))
	var guarded: int = first.blocked[0] + second.blocked[1]
	t.ok(guarded > 0, strong + " blocks")
	t.ok(first.used[0].size() >= 12, "%s uses many moves: %d" % [strong, first.used[0].size()])


func _scripts(t: Check) -> void:
	for level: String in ["normal", "hard"]:
		for input: String in REPEATED:
			var kit := Kit.new()
			var name: String = kit.rules.fighters[1].by_input[input]
			for i: int in 3:
				kit.play(kit.computer(level, 300 + i, 0), Scripts.repeat(kit.rules, 1, name, i * 7))
			t.ok(kit.wins[0] >= kit.wins[1], "%s does not lose to %s over and over: %s" % [level,
					name, str(kit.wins)])
		var blocking := Kit.new()
		for i: int in 3:
			blocking.play(blocking.computer(level, 700 + i, 0), Scripts.blocker())
		t.equal(blocking.wins, [3, 0] as Array[int], level + " gets through a guard")
		t.ok(blocking.quiet < 600, "in less than ten seconds at a time: %d" % blocking.quiet)
