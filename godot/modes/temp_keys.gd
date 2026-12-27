# Temporary keyboard control for both players, until the controls work
# replaces it. Keys are read by position, so layouts do not matter.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")

const KEYS: Array[Dictionary] = [
	{KEY_W: InputWord.UP, KEY_S: InputWord.DOWN, KEY_A: InputWord.LEFT, KEY_D: InputWord.RIGHT,
			KEY_SPACE: InputWord.GUARD},
	{KEY_UP: InputWord.UP, KEY_DOWN: InputWord.DOWN, KEY_LEFT: InputWord.LEFT,
			KEY_RIGHT: InputWord.RIGHT, KEY_CTRL: InputWord.GUARD},
]
const HELP: String = "Player 1: WASD move, Space guard     Player 2: arrows move, Ctrl guard     F1 debug"


static func word(player: int) -> int:
	var result: int = 0
	for key: Key in KEYS[player]:
		if Input.is_physical_key_pressed(key):
			result |= int(KEYS[player][key])
	return result
