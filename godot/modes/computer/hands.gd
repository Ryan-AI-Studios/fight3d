# Turns "do this move" into presses, one relative word per tick, the way a player
# would have to press them.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const History := preload("res://sim/history.gd")
const Actions := preload("res://sim/actions.gd")
const Relative := preload("res://modes/relative_words.gd")

const HOLDS: Dictionary = {"": 0, "toward": Relative.TOWARD, "away": Relative.AWAY,
	"up": InputWord.UP, "down": InputWord.DOWN, "run": Relative.TOWARD,
	"down_toward": Relative.TOWARD, "close": 0}
## Ticks after which a press that could not be made is given up.
const PATIENCE: int = 24

## The move being asked for, or {}.
var wanted: Dictionary = {}
var _released: bool = false
var _downed: bool = false
var _left: int = 0


func busy() -> bool:
	return not wanted.is_empty()


func drop() -> void:
	wanted = {}


func start(move: Dictionary) -> void:
	wanted = move
	_released = false
	_downed = false
	_left = PATIENCE


## The word for this tick. fighter is the computer's own, as it is now.
func next(fighter: Dictionary, rules: Dictionary, tick: int) -> int:
	_left -= 1
	var direction: String = wanted.direction
	var running: bool = fighter.action == Actions.RUN
	if _left < 0 or (direction == "run" and not running):
		drop()
		return 0
	var held: int = HOLDS[direction]
	var button: int = InputWord.BUTTONS[wanted.button]
	if direction == "run":
		# The button must be up before it can count as pressed.
		if int(fighter.word) & button != 0:
			return held
		drop()
		return held | button
	# Everything let go first, so that the direction and button count as new.
	if not _released:
		_released = true
		return 0
	# Down on its own first, and toward with the button.
	if direction == "down_toward" and not _downed:
		_downed = true
		return InputWord.DOWN
	# A plain attack would take a direction pressed a moment ago.
	if direction in ["", "close"] and (running or History.recent_direction(fighter, rules, tick + 1) != 0):
		return 0
	drop()
	return held | button
