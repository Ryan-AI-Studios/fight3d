# Shared helpers for the simulation suites. Not a suite itself.
extends RefCounted

const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")

const U: int = InputWord.UP
const D: int = InputWord.DOWN
const L: int = InputWord.LEFT
const R: int = InputWord.RIGHT
const G: int = InputWord.GUARD
const J: int = InputWord.JUMP

var rules: Dictionary
var state: Dictionary
## Every event since the last reset.
var events: Array = []

var _seed: int = 20261227
var _held: Array[int] = [0, 0]


func _init(names: Array[String] = ["itsuki", "itsuki"]) -> void:
	rules = Loader.load_rules(names).rules
	reset()


func reset() -> void:
	state = Match.new_state(rules)
	events = []


func fighter(player: int) -> Dictionary:
	return state.fighters[player]


## Holds the two words for a number of ticks.
func hold(first: int, second: int = 0, ticks: int = 1) -> void:
	for i: int in ticks:
		events.append_array(Match.advance(state, rules, [first, second]))


func place(player: int, x: int, z: int) -> void:
	state.fighters[player].x = x
	state.fighters[player].z = z


# A private generator, so the inputs never depend on engine randomness.
func next(below: int) -> int:
	_seed = (_seed * 1103515245 + 12345) & 0x7FFFFFFF
	return (_seed >> 8) % below


func seed_with(value: int) -> void:
	_seed = value
	_held = [0, 0]


## A word that is usually held for a while, with guard and buttons mixed in.
func random_word(player: int) -> int:
	if next(12) == 0:
		var directions: Array[int] = [0, U, D, L, R, U | L, U | R, D | L, D | R, L, R]
		var word: int = directions[next(directions.size())]
		if next(5) == 0:
			word |= G
		if next(6) == 0:
			word |= 1 << (4 + next(7))
		_held[player] = word
	elif next(40) == 0:
		_held[player] ^= U
	elif next(9) == 0:
		# Tap an attack button: the press is what counts.
		_held[player] ^= 1 << (4 + next(3))
	return _jumping(_held[player])


# Guard with up, which once jumped, is played as the Jump button.
func _jumping(word: int) -> int:
	return (word & ~(G | U)) | J if word & (G | U) == G | U else word


## As random_word, but coming forward more, so that the fighters meet.
func fight_word(player: int) -> int:
	var word: int = random_word(player)
	var toward: int = R if int(fighter(player).side) > 0 else L
	if word & (L | R) == 0 and next(3) == 0:
		word |= toward
	# Now and then each in turn holds Guard for a while without attacking.
	if (int(state.tick) >> 7) % 4 == player * 2:
		word = (word & ~(InputWord.HORIZONTAL | InputWord.VERTICAL | InputWord.KICK | J | L | R)) | G
	return _jumping(word)
