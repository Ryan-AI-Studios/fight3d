# One integer per player per tick. Directions are screen directions.
extends RefCounted

const UP: int = 1
const DOWN: int = 2
const LEFT: int = 4
const RIGHT: int = 8
const HORIZONTAL: int = 16
const VERTICAL: int = 32
const KICK: int = 64
const ENERGY: int = 128
const GUARD: int = 256
const THROW: int = 512
const ULTIMATE: int = 1024
const JUMP: int = 2048
const ALL: int = 4095

const DIRECTIONS: int = UP | DOWN | LEFT | RIGHT
## Attack buttons, in the order of a fighter's buffers.
const BUTTONS: Array[int] = [HORIZONTAL, VERTICAL, KICK, ENERGY, THROW, ULTIMATE]


## Drops unknown bits, and both of two opposite directions held together.
static func clean(word: int) -> int:
	var result: int = word & ALL
	for pair: int in [UP | DOWN, LEFT | RIGHT]:
		if result & pair == pair:
			result &= ~pair
	return result
