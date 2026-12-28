# The computer's choices, as tables. A new move or defence is a row here, and a
# word for it where the table is read.
extends RefCounted

## Answers to an attack seen coming, in the order tried. against: the kinds of
## attack it works on. ticks: how long before the hit it must still be; a dash
## is clear of a downward swing in about six, and a Deflect has to be up a tick
## before the hit.
const DEFENCE: Array[Dictionary] = [
	{"id": "sidestep", "against": ["vertical"], "ticks": 6},
	{"id": "deflect", "against": ["horizontal", "vertical", "kick"], "ticks": 2},
	{"id": "guard", "against": ["horizontal", "vertical", "kick"], "ticks": 0},
]

## How much more or less an attack is wanted, in percent, by what the opponent is
## seen doing. Looked up by the move's kind, then its height, then "other". A
## throw is no move of the list: throwing.gd decides on it.
const AGAINST: Dictionary = {
	"": {},
	"stand": {"low": 500},
	"duck": {"high": 0, "mid": 400},
	# Nothing has landed for a while: go under a standing guard.
	"break": {"low": 2000, "other": 10},
}


## Energy attacks and the Ultimate are not moves yet. Once they are in the move
## data they are picked with the rest, and what they cost in Energy is checked in
## repertoire.gd, where each move is weighed.
static func wanted(stance: String, move: Dictionary) -> int:
	var table: Dictionary = AGAINST[stance]
	return table.get(move.kind, table.get(move.height, table.get("other", 100)))
