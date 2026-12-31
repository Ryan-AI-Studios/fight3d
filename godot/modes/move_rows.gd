# What a fighter can do, as the rows of the move list: read from the loaded rules,
# and for what the move file does not hold from the few lines below. It knows
# nothing of devices; ui/move_words.gd puts a row into a player's buttons.
extends RefCounted

## In the order shown: [id, title].
const GROUPS: Array = [["standing", "Standing"], ["sides", "Toward and away"], ["down", "Down"],
	["up", "Up"], ["running", "Running"], ["air", "In the air"],
	["stances", "Stances and techniques"], ["energy", "Energy and Ultimate"], ["throws", "Throws"],
	["final", "Final Stroke"], ["defense", "Defense"], ["ground", "On the ground"]]
## Which group a move's direction puts it in. A move of another direction is in
## none, and the suite fails for it.
const BY_DIRECTION: Dictionary = {"": "standing", "toward": "sides", "away": "sides", "down": "down",
	"up": "up", "run": "running", "air": "air", "down_toward": "stances", "perch": "stances",
	"close": "standing"}
## The names of the blocks of a move file that are not moves.
const SPECIAL: Dictionary = {"perch": "Perch", "false_step": "False Step",
	"long_staff": "Long Staff", "stone_echo": "Stone Echo"}
## Jump while lying: each fighter springs up in a way of their own.
const SPRINGS: Dictionary = {"Itsuki": "Kick-up", "Shihou": "Rising handspring"}
const SPRING: String = "Spring up"
## The one word for what a hit does. An ordinary one has none.
const HITS: Dictionary = {"launch": "launches", "knockdown": "knocks down", "heavy": "staggers",
	"push_back": "pushes away"}
const BUTTONS: Dictionary = {"H": "horizontal", "V": "vertical", "K": "kick", "E": "energy",
	"U": "ultimate"}
## Inputs the move files do not hold, as the simulation takes them:
## [group, name, what must be going on, directions, buttons, height, effect].
const OTHERS: Array = [
	["throws", "Throw", "", [], ["throw"], "", "knocks down"],
	["throws", "Throw behind you", "", ["away"], ["throw"], "", "knocks down"],
	["throws", "Break a throw", "grabbed", [], ["throw"], "", ""],
	["final", "Final Stroke", "offered", ["down", "toward"], ["energy"], "", ""],
	# Named and worked as the Movement and Defense lessons say them.
	["defense", "Guard", "held", [], ["guard"], "", ""],
	["defense", "Low guard", "held", ["down"], ["guard"], "", ""],
	["defense", "Deflect", "incoming", ["toward"], ["guard"], "", ""],
	["defense", "Sidestep", "tap", ["up", "down"], [], "", ""],
	["defense", "Walk around", "walk", ["up", "down"], [], "", ""],
	["ground", "Get up", "lying", [], ["guard"], "", ""],
	["ground", SPRING, "lying", [], ["jump"], "", ""],
	["ground", "Roll, one way", "lying", ["up"], [], "", ""],
	["ground", "Roll, the other way", "lying", ["down"], [], "", ""],
]


## The groups a fighter has, in order: {"id", "title", "rows"}. A row is {"name",
## "state", "dirs", "presses", "either", "timed", "height", "hit", "indent"}:
## state is "", "run", "air", "perch", "close", "lying", "grabbed", "offered", "held",
## "incoming", "tap" or "walk", dirs are held or tapped in order (for "tap" and
## "walk" either one of them), presses are buttons one after another, and either are
## buttons of which one is held.
static func groups(fighter: Dictionary) -> Array:
	var rows: Dictionary = {}
	for group: Array in GROUPS:
		rows[group[0]] = []
	var moves: Dictionary = fighter.moves
	for move: Dictionary in moves.values():
		if int(move.string) == 1:
			_add(rows, moves, move, 0, "")
	_specials(rows, fighter)
	for other: Array in OTHERS:
		var name: String = SPRINGS.get(fighter.get("name", ""), SPRING) if other[1] == SPRING \
				else other[1]
		(rows[other[0]] as Array).append(_row(name, other[2], other[3], other[4], other[5], other[6]))
	var result: Array = []
	for group: Array in GROUPS:
		if not (rows[group[0]] as Array).is_empty():
			result.append({"id": group[0], "title": group[1], "rows": rows[group[0]]})
	return result


# A move, then what follows it, each a step further in. under is the group of the
# move before it: one shown in another group does not look like its follow-up.
static func _add(rows: Dictionary, moves: Dictionary, move: Dictionary, indent: int,
		under: String) -> void:
	var group: String = "energy" if int(move.energy) != 0 or int(move.ultimate) != 0 \
			else BY_DIRECTION.get(move.direction, "")
	if group != "":
		var words: PackedStringArray = String(move.input).split(" ")
		var direction: String = move.direction
		if direction != "":
			words.remove_at(0)
		var state: String = direction if direction in ["run", "air", "perch", "close"] else ""
		var dirs: Array = [] if state != "" or direction == "" \
				else Array(direction.split("_"))
		var presses: Array = Array(words).map(func(word: String) -> String: return BUTTONS[word])
		var row: Dictionary = _row(move.name, state, dirs, presses, move.height,
				HITS.get(move.on_hit, ""))
		row.indent = indent if under == "" or under == group else 0
		row.timed = under != "" and _timed(moves, move.name)
		indent = row.indent
		(rows[group] as Array).append(row)
	var after: Array = (move.follow as Array).duplicate()
	if move.rhythm != "" and not after.has(move.rhythm):
		after.append(move.rhythm)
	for name: String in after:
		_add(rows, moves, moves[name], indent + 1, group)


# Whether a move comes out only when pressed as the one before it lands.
static func _timed(moves: Dictionary, name: String) -> bool:
	return moves.values().any(func(move: Dictionary) -> bool:
			return move.rhythm == name and not (move.follow as Array).has(name))


static func _specials(rows: Dictionary, fighter: Dictionary) -> void:
	var at: int = 0
	if fighter.has("perch"):
		# The stance, then what is done from it.
		var stances: Array = rows.stances
		var above: Array = stances.filter(func(row: Dictionary) -> bool: return row.state == "perch")
		for row: Dictionary in above:
			stances.erase(row)
			row.indent += 1
		var perch: Dictionary = _block("perch", fighter.perch.input)
		for row: Dictionary in [perch] + above:
			stances.insert(at, row)
			at += 1
	if fighter.has("false_step"):
		(rows.stances as Array).append(_block("false_step", fighter.false_step.input))
	if fighter.has("long_staff"):
		var long: Dictionary = _row(SPECIAL.long_staff, "", [], [], "", "")
		long.either = ["horizontal", "vertical"]
		(rows.stances as Array).append(long)
	if fighter.has("stone_echo"):
		(rows.energy as Array).append(_block("stone_echo", fighter.stone_echo.input))


static func _block(id: String, input: String) -> Dictionary:
	var words: PackedStringArray = input.split(" ")
	return _row(SPECIAL[id], "", Array(words[0].split("_")), [BUTTONS[words[1]]], "", "")


static func _row(name: String, state: String, dirs: Array, presses: Array, height: String,
		hit: String) -> Dictionary:
	return {"name": name, "state": state, "dirs": dirs, "presses": presses, "either": [],
			"timed": false, "height": height, "hit": hit, "indent": 0}
