# The computer's choices, as tables. A new move or defence is a row here, and a
# word for it where the table is read.
extends RefCounted

## Answers to an attack seen coming, in the order tried. against: the kinds of
## attack it works on. ticks: how long before the hit it must still be; a dash
## is clear of a downward swing in about six, and a Deflect has to be up a tick
## before the hit, and locked: only once a beam's aim no longer turns. Shots are
## answered in energy_use.gd, by where they are.
const DEFENCE: Array[Dictionary] = [
	# A climb, for one who has Perch: it has to be up before the hit.
	{"id": "perch", "against": ["horizontal", "kick"], "ticks": 11},
	{"id": "sidestep", "against": ["vertical"], "ticks": 6},
	{"id": "leave_lane", "against": ["beam"], "ticks": 7},
	{"id": "deflect", "against": ["horizontal", "vertical", "kick"], "ticks": 2},
	{"id": "guard", "against": ["horizontal", "vertical", "kick", "beam"], "ticks": 0},
]

## How much more or less an attack is wanted, in percent, by what the opponent is
## seen doing. Looked up by the move's kind, then its height, then "other". A
## throw is no move of the list: throwing.gd decides on it.
const AGAINST: Dictionary = {
	"": {},
	"stand": {"low": 500},
	"duck": {"high": 0, "mid": 400},
	# Up on the staff, only what strikes it is any use.
	"perch": {"low": 200, "vertical": 200, "horizontal": 0, "kick": 0},
	# Nothing has landed for a while: go under a standing guard.
	"break": {"low": 2000, "other": 10},
}


static func wanted(stance: String, move: Dictionary) -> int:
	var table: Dictionary = AGAINST[stance]
	# A low sweep or kick strikes the staff as a Vertical does.
	if stance == "perch" and move.height == "low":
		return table.low
	return table.get(move.kind, table.get(move.height, table.get("other", 100)))
