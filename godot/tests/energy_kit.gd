# Plays Energy Attacks with real inputs. Not a suite.
extends RefCounted

const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")

const E: int = InputWord.ENERGY
const U: int = InputWord.ULTIMATE

var k := Kit.new()


## A fresh match, this far apart, with these bars.
func start(distance: int = 12000, mine: int = 300, theirs: int = 100) -> void:
	k.reset()
	k.place(0, -distance / 2, 0)
	k.place(1, distance - distance / 2, 0)
	k.fighter(0).energy = mine
	k.fighter(1).energy = theirs


## The word of a move of Energy for the given player, who faces the other.
func word(name: String, player: int = 0) -> int:
	var toward: int = Kit.R if player == 0 else Kit.L
	var away: int = Kit.L if player == 0 else Kit.R
	match name:
		"Loose Wind":
			return E
		"Horizon":
			return toward | E
		"Drawn Breath":
			return away | E
	return U


## Presses a move for one player and nothing for the other.
func press(name: String, player: int = 0, other: int = 0) -> void:
	var words: Array = [other, other]
	words[player] = word(name, player)
	k.hold(words[0], words[1])


func events(kind: String) -> Array:
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


## Plays on, with the given words held, until the event turns up. Returns the
## ticks it took, or -1.
func until(kind: String, first: int = 0, second: int = 0, limit: int = 200) -> int:
	for i: int in limit:
		if not events(kind).is_empty():
			return i
		k.hold(first, second)
	return -1
