# Input words seen from a fighter's own side: RIGHT means toward the opponent and
# LEFT means away. The computer decides in these, and recordings are kept in
# them, so both still work when the fighters change sides.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")

const TOWARD: int = InputWord.RIGHT
const AWAY: int = InputWord.LEFT
const SIDEWAYS: int = InputWord.LEFT | InputWord.RIGHT


## side is +1 when the opponent is to the right on screen. The same call turns a
## screen word into a relative one.
static func mirrored(word: int, side: int) -> int:
	if side > 0:
		return word
	var result: int = word & ~SIDEWAYS
	if word & InputWord.LEFT != 0:
		result |= InputWord.RIGHT
	if word & InputWord.RIGHT != 0:
		result |= InputWord.LEFT
	return result


## The side the simulation will read this word from: the one it latched while the
## same direction stays held, and otherwise where the opponent is now.
static func side_for(relative: int, fighter: Dictionary, opponent: Dictionary, view: int) -> int:
	var held: int = int(fighter.word) & SIDEWAYS
	if held != 0 and mirrored(relative, fighter.side) & SIDEWAYS == held:
		return fighter.side
	return Intent.side_of(fighter, opponent, view)


## The same side for a word already in screen directions, as a controller gives it.
static func side_reading(screen: int, fighter: Dictionary, opponent: Dictionary, view: int) -> int:
	var held: int = int(fighter.word) & SIDEWAYS
	if held != 0 and screen & SIDEWAYS == held:
		return fighter.side
	return Intent.side_of(fighter, opponent, view)


static func to_screen(relative: int, fighter: Dictionary, opponent: Dictionary, view: int) -> int:
	var side: int = side_for(relative, fighter, opponent, view)
	var screen: int = mirrored(relative, side)
	# The same screen direction as is held would be read from the old side, so
	# it is let go for a tick and pressed again.
	var held: int = int(fighter.word) & SIDEWAYS
	if held != 0 and side != fighter.side and screen & SIDEWAYS == held:
		return relative & ~SIDEWAYS
	return screen
