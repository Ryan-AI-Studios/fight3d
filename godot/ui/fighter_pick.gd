# Choosing the two fighters, after the mode: one short list for each side, and
# Back goes a list back. The same controller or keyboard may choose both.
extends RefCounted

const NAMES: Array = [["itsuki", "Itsuki"], ["shihou", "Shihou"]]
## The title of each side's list, by mode.
const TITLES: Dictionary = {
	"two": ["Player 1's fighter", "Player 2's fighter"],
	"computer": ["Your fighter", "The computer's fighter"],
	"practice": ["Your fighter", "The dummy's fighter"],
}

var mode: String = ""
var level: String = "normal"
## The side being chosen for, 0 or 1.
var side: int = 0
## What each side chose last, to start the next list on.
var chosen: Array[String] = ["itsuki", "itsuki"]


func begin(new_mode: String, new_level: String) -> void:
	mode = new_mode
	level = new_level
	side = 0


func picking() -> bool:
	return mode != ""


func title() -> String:
	return TITLES[mode][side]


func items() -> Array:
	return NAMES + [["back", "Back"]]


## Takes this side's fighter. True once both are chosen.
func choose(id: String) -> bool:
	chosen[side] = id
	if side == 1:
		return true
	side = 1
	return false


## A list back. False if there was none left, and choosing is over.
func back() -> bool:
	if side == 1:
		side = 0
		return true
	mode = ""
	return false
