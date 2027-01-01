# A direct way into each mode, for tests and pictures:
# -- --mode=two|computer|practice|lesson [--level=easy|normal|hard]
# [--fighters=itsuki,shihou] [--lesson=id]
extends RefCounted

const Levels := preload("res://modes/computer/levels.gd")
const FighterPick := preload("res://ui/fighter_pick.gd")


## [mode, what start takes with it]; the mode is "" if none was asked for.
## Named fighters are chosen in picked. modes are the ones there are.
static func read(args: PackedStringArray, picked: FighterPick, modes: Array[String]) -> Array:
	var mode: String = ""
	var level: String = "normal"
	var lesson: String = ""
	for arg: String in args:
		if arg.begins_with("--mode=") and modes.has(arg.get_slice("=", 1)):
			mode = arg.get_slice("=", 1)
		elif arg.begins_with("--level=") and Levels.NAMES.has(arg.get_slice("=", 1)):
			level = arg.get_slice("=", 1)
		elif arg.begins_with("--fighters="):
			var named: PackedStringArray = arg.get_slice("=", 1).split(",")
			var known: Array = FighterPick.NAMES.map(func(item: Array) -> String: return item[0])
			if named.size() == 2 and known.has(named[0]) and known.has(named[1]):
				picked.chosen.assign(named)
		elif arg.begins_with("--lesson="):
			lesson = arg.get_slice("=", 1)
	return [mode, lesson if mode == "lesson" else level]
