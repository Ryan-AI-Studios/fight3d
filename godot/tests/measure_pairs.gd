# Itsuki against Shihou, both played by the computer at one level, half the
# rounds from each side. Prints who won and which moves did the damage. Not a
# suite. Run: Godot --headless --path godot --script res://tests/measure_pairs.gd
# -- [rounds] [level] [start of Shihou's Ultimate, to try another]
extends SceneTree

const Kit := preload("res://tests/computer_kit.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var count: int = 200 if args.is_empty() else args[0].to_int()
	if count < 2:
		print("usage: measure_pairs.gd -- [matches, 2 or more] [easy, normal or hard]")
		quit(1)
		return
	for level: String in (["easy", "normal", "hard"] if args.size() < 2 else [args[1]]):
		var wins: Dictionary = {"itsuki": 0, "shihou": 0, "draw": 0}
		var damage: Dictionary = {"itsuki": {}, "shihou": {}}
		var used: Dictionary = {"itsuki": {}, "shihou": {}}
		var ticks: int = 0
		var copies: Array[int] = [0, 0, 0, 0]
		for side: int in 2:
			var names: Array[String] = [NAMES[side], NAMES[1 - side]]
			var kit := Kit.new(names)
			if args.size() > 2 and args[2].to_int() > 0:
				var move: Dictionary = kit.rules.fighters[names.find("shihou")].moves[
						"Five Finger Mountain"]
				move.total = int(move.total) + args[2].to_int() - int(move.start)
				move.start = args[2].to_int()
			kit.series(level, level, count / 2, 1000 + side * 7000)
			wins[names[0]] += kit.wins[0]
			wins[names[1]] += kit.wins[1]
			wins.draw += kit.draws
			ticks += kit.ticks
			var mine: int = names.find("shihou")
			var tallies: Array = [kit.copies, kit.copy_hits, kit.covered, kit.decided]
			for n: int in 4:
				copies[n] += tallies[n][mine]
			for i: int in 2:
				_add(damage[names[i]], kit.damage[i])
				_add(used[names[i]], kit.used[i])
		print("%s: Itsuki %d, Shihou %d, drawn %d of %d. Shihou wins %.0f%% of those decided. %.1f s a round."
				% [level, wins.itsuki, wins.shihou, wins.draw, count / 2 * 2,
				100.0 * wins.shihou / maxi(wins.itsuki + wins.shihou, 1),
				float(ticks) / 60.0 / maxi(count / 2 * 2, 1)])
		print("  Stone Echo: %d cast, %d blows landed, %d of them while Shihou was deflected, "
				% [copies[0], copies[1], copies[2]] + "%d rounds ended by one of those." % copies[3])
		for name: String in NAMES:
			print("  %s damage by move: %s" % [name, _top(damage[name], 7)])
			print("  %s moves begun: %s" % [name, _top(used[name], 7)])
	quit()


func _add(into: Dictionary, from: Dictionary) -> void:
	for name: String in from:
		into[name] = int(into.get(name, 0)) + int(from[name])


func _top(tally: Dictionary, count: int) -> String:
	var total: int = 0
	for name: String in tally:
		total += int(tally[name])
	var names: Array = tally.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return tally[a] > tally[b])
	return ", ".join(PackedStringArray(names.slice(0, count).map(
			func(name: String) -> String: return "%s %.0f%%" % [name, 100.0 * tally[name] / maxi(total, 1)])))
