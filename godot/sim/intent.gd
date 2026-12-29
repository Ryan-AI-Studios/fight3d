# Turns a raw input word into directions relative to the opponent.
extends RefCounted

const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")

const TOWARD: int = 1
const AWAY: int = 2
const UP: int = 4
const DOWN: int = 8
## Only used in the press history, beside the four directions.
const GUARD: int = 16
## Only used beside the direction kept with a button: Down, then Toward.
const SEQUENCE: int = 32
const DIRECTIONS: int = TOWARD | AWAY | UP | DOWN


## Reads one input for a fighter. Returns what was newly pressed this tick.
## side says which way left and right mean, and is latched while a direction is
## held, so a turning view cannot flip a held run. It is read again for a new
## left or right, or from neutral. up_side says which way round the opponent up
## goes. It is read only when up or down is pressed, so a step keeps its way.
static func read(fighter: Dictionary, opponent: Dictionary, view: int, raw: int) -> Dictionary:
	var word: int = InputWord.clean(raw)
	var before: int = fighter.word
	var sideways: int = word & (InputWord.LEFT | InputWord.RIGHT)
	var changed: bool = sideways != 0 and sideways != before & (InputWord.LEFT | InputWord.RIGHT)
	if changed or word & InputWord.DIRECTIONS == 0:
		fighter.side = side_of(fighter, opponent, view)
	var vertical: int = word & (InputWord.UP | InputWord.DOWN)
	if vertical != 0 and vertical != before & (InputWord.UP | InputWord.DOWN):
		fighter.up_side = side_of(fighter, opponent, view)
	var side: int = fighter.side
	var held: int = relative(word, side)
	# Last tick's word is read the same way round, or a new key could look held.
	var pressed: int = held & ~relative(before, side)
	if word & InputWord.GUARD != 0 and before & InputWord.GUARD == 0:
		pressed |= GUARD
	var buttons: int = word & ~before
	fighter.word = word
	fighter.held = held
	return {"pressed": pressed, "buttons": buttons}


## +1 when the opponent is to the right on screen, -1 to the left.
## Keeps the current side when the two are exactly in line with the camera.
static func side_of(fighter: Dictionary, opponent: Dictionary, view: int) -> int:
	var across: int = (int(opponent.x) - int(fighter.x)) * Fx.cosine(view) \
			+ (int(opponent.z) - int(fighter.z)) * Fx.sine(view)
	if across == 0:
		return fighter.side
	return signi(across)


static func relative(word: int, side: int) -> int:
	var held: int = 0
	if word & InputWord.UP != 0:
		held |= UP
	if word & InputWord.DOWN != 0:
		held |= DOWN
	var toward_bit: int = InputWord.RIGHT if side > 0 else InputWord.LEFT
	var away_bit: int = InputWord.LEFT if side > 0 else InputWord.RIGHT
	if word & toward_bit != 0:
		held |= TOWARD
	if word & away_bit != 0:
		held |= AWAY
	return held


## World heading of a held direction. Up was into the screen when pressed.
## toward_angle is the heading from the fighter to the opponent.
static func heading(held: int, toward_angle: int, up_side: int) -> int:
	var x: int = int(held & TOWARD != 0) - int(held & AWAY != 0)
	var z: int = int(held & UP != 0) - int(held & DOWN != 0)
	var eighth: int = Fx.QUARTER_TURN >> 1
	var turn: int = 0
	if x == 0:
		turn = z * Fx.QUARTER_TURN
	elif x > 0:
		turn = z * eighth
	else:
		turn = Fx.HALF_TURN if z == 0 else z * (Fx.HALF_TURN - eighth)
	return (toward_angle - up_side * turn) & Fx.MASK
