# Where the computer will use what arrives later. Each returns a relative word, or
# -1 to leave the choice to the rest of the computer.
extends RefCounted

const Mind := preload("res://modes/computer/mind.gd")


## Throws: a choice of attack up close, mostly against a held guard.
static func throw_word(_mind: Mind) -> int:
	return -1


## Deflect: an answer to a strike or projectile seen coming.
static func deflect_word(_mind: Mind) -> int:
	return -1


## Energy attacks and the Ultimate: spent when the meter and the range allow.
static func energy_word(_mind: Mind) -> int:
	return -1
