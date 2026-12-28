# The player's last inputs, newest first, in words and with how long each was held.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Relative := preload("res://modes/relative_words.gd")

const KEPT: int = 14
const LONGEST: int = 99
const NAMES: Array = [[InputWord.UP, "up"], [InputWord.DOWN, "down"], [Relative.TOWARD, "toward"],
	[Relative.AWAY, "away"], [InputWord.GUARD, "Guard"], [InputWord.JUMP, "Jump"],
	[InputWord.HORIZONTAL, "H"], [InputWord.VERTICAL, "V"], [InputWord.KICK, "K"],
	[InputWord.ENERGY, "Energy"], [InputWord.THROW, "Throw"], [InputWord.ULTIMATE, "Ultimate"]]

var _entries: Array[Array] = [] # [relative word, ticks]


func clear() -> void:
	_entries.clear()


## Call once for each tick with the word as seen from the player's side.
func add(word: int) -> void:
	if not _entries.is_empty() and _entries[0][0] == word:
		_entries[0][1] = mini(int(_entries[0][1]) + 1, LONGEST)
		return
	if _entries.is_empty() and word == 0:
		return
	_entries.push_front([word, 1])
	if _entries.size() > KEPT:
		_entries.pop_back()


static func describe(word: int) -> String:
	var parts: PackedStringArray = []
	for name: Array in NAMES:
		if word & int(name[0]) != 0:
			parts.append(name[1])
	return "-" if parts.is_empty() else " + ".join(parts)


func text() -> String:
	var lines: PackedStringArray = []
	for entry: Array in _entries:
		lines.append("%2d   %s" % [entry[1], describe(entry[0])])
	return "\n".join(lines)
