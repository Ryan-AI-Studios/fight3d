# Plays every level against every other, and against scripts, without a window,
# and prints what happened. Not a suite: it takes several minutes.
# Run: Godot --headless --path godot --script res://tests/measure_computer.gd -- [rounds]
extends SceneTree

const Kit := preload("res://tests/computer_kit.gd")
const Scripts := preload("res://tests/script_players.gd")

const LEVELS: Array[String] = ["easy", "normal", "hard"]


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var count: int = 100 if args.is_empty() else args[0].to_int()
	if args.has("scripts"):
		for level: String in LEVELS:
			_against_scripts(level)
		quit()
		return
	if count < 2:
		printerr("Rounds must be at least 2.")
		quit(1)
		return
	var use: Dictionary = {}
	for a: int in 3:
		for b: int in range(a, 3):
			# The stronger level plays each side for half of the rounds.
			var kit := Kit.new()
			var swapped := Kit.new()
			kit.series(LEVELS[b], LEVELS[a], count / 2, 1000)
			swapped.series(LEVELS[a], LEVELS[b], count / 2, 5000)
			var high: int = kit.wins[0] + swapped.wins[1]
			var low: int = kit.wins[1] + swapped.wins[0]
			print("%s against %s: %d won, %d lost, %d drawn of %d. Average %.1f s." % [LEVELS[b],
					LEVELS[a], high, low, kit.draws + swapped.draws, count / 2 * 2,
					float(kit.ticks + swapped.ticks) / 60.0 / float(count / 2 * 2)])
			print("  longest without a hit %.1f s, longest standing still %.1f s" % [
					maxi(kit.quiet, swapped.quiet) / 60.0,
					maxi(maxi(kit.idle[0], kit.idle[1]), maxi(swapped.idle[0], swapped.idle[1])) / 60.0])
			var sides: Array = [[LEVELS[b], kit, 0, swapped, 1], [LEVELS[a], kit, 1, swapped, 0]]
			for side: Array in sides:
				var one: Kit = side[1]
				var two: Kit = side[3]
				var guarded: int = one.blocked[side[2]] + two.blocked[side[4]]
				var taken: int = guarded + one.landed[1 - int(side[2])] + two.landed[1 - int(side[4])]
				print("  %s blocks %d of %d attacks that reach it (%d%%)" % [side[0], guarded, taken,
						guarded * 100 / maxi(taken, 1)])
				var mine: int = side[2]
				var theirs: int = side[4]
				print("  %s reaches to throw %d, grabs %d, breaks %d; Deflects %d, worked %d" % [side[0],
						one.reached[mine] + two.reached[theirs], one.grabbed[mine] + two.grabbed[theirs],
						one.escaped[mine] + two.escaped[theirs], one.deflects[mine] + two.deflects[theirs],
						one.deflected[mine] + two.deflected[theirs]])
				print("  %s dashes clear of %d downward swings" % [side[0],
						one.dodged[side[2]] + two.dodged[side[4]]])
				var tally: Dictionary = use.get_or_add(side[0], {})
				for source: Dictionary in [one.used[side[2]], two.used[side[4]]]:
					for name: String in source:
						tally[name] = int(tally.get(name, 0)) + int(source[name])
	for level: String in LEVELS:
		var total: int = 0
		for name: String in use[level]:
			total += int(use[level][name])
		var names: Array = use[level].keys()
		names.sort_custom(func(x: String, y: String) -> bool: return use[level][x] > use[level][y])
		var parts: PackedStringArray = []
		for name: String in names:
			parts.append("%s %.1f%%" % [name, 100.0 * use[level][name] / total])
		print("%s uses (%d attacks, %d moves): %s" % [level, total, names.size(), ", ".join(parts)])
	for level: String in LEVELS:
		_against_scripts(level)
	quit()


func _against_scripts(level: String) -> void:
	var lost: PackedStringArray = []
	var won: int = 0
	var drawn: int = 0
	var played: int = 0
	var worst: int = 1000
	for name: String in Scripts.move_names():
		var kit := Kit.new()
		var mine: int = 0
		for i: int in 4:
			kit.play(kit.computer(level, 300 + i, 0), Scripts.repeat(kit.rules, 1, name, i * 7))
		mine = kit.wins[0]
		won += mine
		drawn += kit.draws
		played += 4
		if kit.wins[1] > 0:
			lost.append("%s %d of 4" % [name, kit.wins[1]])
	print("%s against one attack repeated: %d won, %d drawn of %d. Lost rounds: %s" % [level, won,
			drawn, played, "none" if lost.is_empty() else ", ".join(lost)])
	var kit := Kit.new()
	for i: int in 20:
		kit.play(kit.computer(level, 700 + i, 0), Scripts.blocker())
	print("%s against only blocking: %d won, %d lost, %d drawn, longest without a hit %.1f s" % [level,
			kit.wins[0], kit.wins[1], kit.draws, kit.quiet / 60.0])
