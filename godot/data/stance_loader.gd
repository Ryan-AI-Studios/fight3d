# Reads a fighter's stances, and what a move gains by being held, from the move
# file.
extends RefCounted

## Each block's fields: a whole number of at least 1, but input which is text.
const BLOCKS: Dictionary = {
	"perch": ["input", "enter_ticks", "up_from", "stay_ticks", "hop_ticks"],
	"false_step": ["input", "ticks", "reach_cm"],
	"long_staff": ["at_tick", "reach_cm", "start_ticks", "rest_ticks"],
	"stone_echo": ["input", "cost", "cast_ticks", "rest_ticks", "hop_cm", "last_ticks",
			"delay_ticks", "damage_percent"],
}


## The one way into Perch that the cancel out of a move and the computer know.
const PERCH_INPUT: String = "away K"


## Puts each block the file has into result and returns "", or what is wrong.
## taken holds the inputs that moves already use, and gains those of the blocks.
static func read(data: Dictionary, taken: Dictionary, result: Dictionary) -> String:
	for name: String in BLOCKS:
		if not data.has(name):
			continue
		var fields: Array = BLOCKS[name]
		if typeof(data[name]) != TYPE_DICTIONARY or (data[name] as Dictionary).size() != fields.size():
			return "%s needs exactly: %s" % [name, ", ".join(fields)]
		var block: Dictionary = (data[name] as Dictionary).duplicate()
		for field: String in fields:
			var wanted: int = TYPE_STRING if field == "input" else TYPE_INT
			if not block.has(field) or typeof(block[field]) != wanted:
				return "%s: %s is missing or of the wrong type" % [name, field]
			if wanted == TYPE_INT and int(block[field]) < 1:
				return "%s: %s must be at least 1" % [name, field]
		if name == "perch" and block.input != PERCH_INPUT:
			return "perch: input must be %s" % PERCH_INPUT
		if name == "stone_echo" and block.input != "away E":
			return "stone_echo: input must be away E"
		if block.has("input"):
			if taken.has(block.input):
				return "%s: a move already uses the input %s" % [name, block.input]
			taken[block.input] = name
		if block.has("reach_cm") and name == "false_step":
			block["reach"] = int(block.reach_cm) * 100
		if block.has("hop_cm"):
			block["hop"] = int(block.hop_cm) * 100
		result[name] = block
	if result.has("perch") and int(result.perch.up_from) > int(result.perch.enter_ticks):
		return "perch: up_from must fall within enter_ticks"
	return ""


## How many of the blocks the file has.
static func count(data: Dictionary) -> int:
	return BLOCKS.keys().filter(func(name: String) -> bool: return data.has(name)).size()


## Gives each move that grows its long form, under "long". Block and hit stun
## stay, so a long move is left as much worse as it takes longer to recover.
static func grow(moves: Dictionary, block: Dictionary) -> void:
	for move: Dictionary in moves.values():
		if int(move.grows) == 0 or move.direction in ["air", "perch", "close"] \
				or not (move.kind == "horizontal" and int(move.button) == 0
				or move.kind == "vertical" and int(move.button) == 1):
			continue
		var long: Dictionary = move.duplicate()
		long.start = int(move.start) + int(block.start_ticks)
		long.rest = int(move.rest) + int(block.rest_ticks)
		long.total = int(move.total) + int(block.start_ticks) + int(block.rest_ticks)
		long.reach = int(move.reach) + int(block.reach_cm) * 100
		long.grown = 1
		move["long"] = long
