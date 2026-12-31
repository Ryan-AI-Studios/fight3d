# Two fighters who keep attacking each other, from a fixed seed, for the flash
# count and the timing of a real match. Not a suite.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")

const BUTTONS: Array[int] = [InputWord.HORIZONTAL, InputWord.VERTICAL, InputWord.KICK]
## Farther apart than this and each comes forward.
const CLOSE: int = 17000
## The matches a flash count is judged by. The first is the one a run takes when
## none is named.
const SEEDS: Array[int] = [20261227, 7, 1009]

var _random := RandomNumberGenerator.new()
var _held: Array[int] = [0, 0]


func _init(seed_of_match: int = SEEDS[0]) -> void:
	_random.seed = seed_of_match


func words(state: Dictionary) -> Array:
	var result: Array = [0, 0]
	for i: int in 2:
		var me: Dictionary = state.fighters[i]
		var other: Dictionary = state.fighters[1 - i]
		var forward: bool = Intent.side_of(me, other, state.view) > 0
		var toward: int = InputWord.RIGHT if forward else InputWord.LEFT
		var away: int = InputWord.LEFT if forward else InputWord.RIGHT
		if int(state.tick) % 8 == 0:
			var choice: int = _random.randi_range(0, 9)
			var direction: int = [0, 0, toward, away, InputWord.UP, InputWord.DOWN][_random.randi_range(0, 5)]
			_held[i] = direction
			if choice < 6:
				_held[i] |= BUTTONS[_random.randi_range(0, 2)]
			elif choice == 6:
				_held[i] = InputWord.GUARD
			elif choice == 7:
				_held[i] = InputWord.JUMP
		# A button counts when pressed, so it is let go between presses.
		var word: int = _held[i] if int(state.tick) % 8 < 3 or _held[i] == InputWord.GUARD else 0
		if absi(int(me.x) - int(other.x)) + absi(int(me.z) - int(other.z)) > CLOSE:
			word = (word & ~away) | toward
		result[i] = word
	return result
