# The computer offered the Final Stroke: whether it takes it, and after what
# pause. It walks in if it must, then presses as a player would.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Relative := preload("res://modes/relative_words.gd")
const Mind := preload("res://modes/computer/mind.gd")

## It stops this far inside the reach.
const MARGIN: int = 3000
## Down, let go, then toward with Energy, one word a tick.
const PRESSES: Array[int] = [InputWord.DOWN, InputWord.DOWN, 0,
	Relative.TOWARD | InputWord.ENERGY, Relative.TOWARD | InputWord.ENERGY]

var _mind: Mind
var _at: int = -1
var _takes: bool = false
var _step: int = 0


func _init(mind: Mind) -> void:
	_mind = mind


func reset() -> void:
	_at = -1
	_step = 0


func word() -> int:
	var me: Dictionary = _mind.me
	# The pause is counted from when it can move, however long its blow took.
	if _at < 0:
		if not _mind.can_act():
			return 0
		_takes = _mind.dice.chance(_mind.level.final_percent)
		_at = _mind.tick + int(_mind.level.final_wait) + _mind.dice.below(20)
	if not _takes or _mind.tick < _at or not _mind.can_act() and _step == 0:
		return 0
	if _step == 0 and _mind.distance > int(_mind.rules.combat.final_reach) - MARGIN:
		return Relative.TOWARD
	# Still running in: everything is let go before the input begins.
	if _step == 0 and int(me.word) != 0:
		return 0
	var result: int = PRESSES[_step]
	_step = (_step + 1) % PRESSES.size()
	return result
