# The computer and the stone copy: it guards or steps out of the way of the
# opponent's when it sees it strike, and casts its own now and then. For fighters
# without one every answer here is "nothing".
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const EchoCast := preload("res://sim/echo_cast.gd")
const Relative := preload("res://modes/relative_words.gd")
const Mind := preload("res://modes/computer/mind.gd")

## Ticks between two thoughts of casting.
const LOOK: int = 24
## Nearer than this there is no time to cast.
const CAST_FROM: int = 18000
const ENERGY_BUTTON: int = 3

var _mind: Mind
## Whether the strike seen was decided on, what against it, and till when that
## is held.
var _seen_strike: bool = false
var _word: int = -1


func _init(mind: Mind) -> void:
	_mind = mind


func reset() -> void:
	_seen_strike = false
	_word = -1


## A word against the opponent's copy as it was last seen, or -1 for none.
func answer() -> int:
	var seen: Dictionary = _mind.sight.seen
	if seen.is_empty() or int(seen.echo_tick) == 0:
		reset()
		return -1
	var move: Dictionary = _mind.theirs.moves[seen.echo_move]
	if int(seen.echo_long) != 0:
		move = move.long
	var along: int = int(seen.echo_tick) + _mind.tick - int(seen.tick)
	var dx: int = int(seen.echo_x) - int(_mind.me.x)
	var dz: int = int(seen.echo_z) - int(_mind.me.z)
	var far: int = _mind.theirs.span(move) + 4000
	if along >= int(move.start) + int(move.live) or dx * dx + dz * dz > far * far:
		return -1
	if not _seen_strike:
		_seen_strike = true
		_word = _decide(move)
	# One step is a press and no more.
	var word: int = _word
	if word == InputWord.UP or word == InputWord.DOWN:
		_word = 0
	return word


func _decide(move: Dictionary) -> int:
	var level: Dictionary = _mind.level
	var dice: Mind.Dice = _mind.dice
	if dice.chance(level.sidestep_percent) and move.kind == "vertical":
		return InputWord.UP if dice.chance(50) else InputWord.DOWN
	if not dice.chance(level.defend_percent):
		return -1
	var low: bool = (move.height == "low") == dice.chance(level.right_guard_percent)
	return InputWord.GUARD | InputWord.DOWN if low else InputWord.GUARD


## Casts when the bar pays and there is room for it, and returns whether it did.
func start() -> bool:
	var block: Dictionary = EchoCast.of(_mind.me, _mind.rules)
	if block.is_empty() or _mind.tick % LOOK != 0 or int(_mind.me.echo) != 0 \
			or int(_mind.me.energy) < int(block.cost) * int(_mind.rules.combat.energy_segment):
		return false
	if not _mind.opponent_down() and _mind.distance < CAST_FROM:
		return false
	if not _mind.dice.chance(int(_mind.level.energy_percent)):
		return false
	_mind.hands.start({"direction": "away", "button": ENERGY_BUTTON})
	return true
