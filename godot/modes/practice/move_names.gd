# The names and presses of a fighter's special moves, for Free Practice.
extends RefCounted

const WORDS: Dictionary = {"H": "Horizontal", "V": "Vertical", "K": "Kick", "E": "Energy",
		"U": "Ultimate"}
const GAP: String = "     "


## Energy moves, then ground techniques and stances, then what is done from the
## staff: a line for each that the fighter has any of.
static func line(fighter: Dictionary) -> String:
	var moves: Array = fighter.moves.values()
	var rhythms: Array = moves.map(func(move: Dictionary) -> String: return move.get("rhythm", ""))
	var spent: PackedStringArray = []
	var ground: PackedStringArray = []
	var above: PackedStringArray = []
	for move: Dictionary in moves:
		var named: String = "%s: %s" % [move.name, _words(move.input)]
		if int(move.energy) != 0 or int(move.ultimate) != 0:
			spent.append(named)
		elif move.direction == "perch":
			above.append("%s: %s" % [move.name, _words(move.input.trim_prefix("perch "))])
		elif rhythms.has(move.name) or move.cancel == "perch":
			ground.append(named)
	if fighter.has("stone_echo"):
		spent.append("Stone Echo: " + _words(fighter.stone_echo.input))
	if fighter.has("false_step"):
		ground.append("False Step: " + _words(fighter.false_step.input))
	if fighter.has("long_staff"):
		ground.append("Long Staff: hold Horizontal or Vertical")
	if fighter.has("perch"):
		above.insert(0, "Perch: %s, and on the staff" % _words(fighter.perch.input))
	var lines: PackedStringArray = []
	for part: PackedStringArray in [spent, ground, above]:
		if not part.is_empty():
			lines.append(GAP.join(part))
	return "\n".join(lines)


static func _words(input: String) -> String:
	var words: PackedStringArray = []
	for word: String in input.split(" "):
		words.append(WORDS.get(word, word.replace("_", "-")))
	return " ".join(words)
