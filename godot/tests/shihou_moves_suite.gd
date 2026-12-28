# Every one of Shihou's moves played against a dummy, as moves_suite.gd does
# Itsuki's, and what is his alone: the input that does nothing yet.
extends "res://tests/moves_suite.gd"

const InputWord := preload("res://sim/input_word.gd")

## The page's table: name, start, block, hit.
const OWN: Array = [
	["Lazy Swing", 16, -5, 5], ["Other Way", 15, -8, 4], ["Pole Drop", 19, -9, 5],
	["Double Drop", 16, -11, "knockdown"], ["Scratch", 12, -2, 7], ["Scratch Scratch", 11, -6, 5],
	["Millwheel", 20, -8, 4], ["Stone Poke", 17, -10, 3], ["Shoulder Roll", 22, -7, "knockdown"],
	["Tail Feint", 27, -4, 10], ["Skyhook", 23, -18, "launch"], ["Grass Sweep", 22, -15, 0],
	["Toe Crusher", 20, -13, 2], ["Low Swipe", 14, -8, 2], ["Monkey Leap", 23, -6, 5],
	["Mountain Fall", 30, -9, "knockdown"], ["Two-Foot Stamp", 21, -5, 7],
	["Tumbling Swing", 20, -9, "knockdown"], ["Vaulting Kick", 22, -10, "knockdown"],
	["Baseball Slide", 16, -17, "knockdown"],
]
const OWN_AIR: Array = [["Air Swing", 12, 40], ["Air Smash", 15, 65], ["Air Kick", 9, 30]]
## Name, live, rest, height, reach in cm, damage.
const OWN_BODY: Dictionary = {
	"Lazy Swing": [3, 18, "high", 215, 45], "Other Way": [4, 21, "mid", 215, 50],
	"Pole Drop": [3, 23, "mid", 230, 75], "Double Drop": [3, 25, "mid", 230, 70],
	"Scratch": [2, 16, "high", 110, 30], "Scratch Scratch": [2, 19, "mid", 115, 30],
	"Millwheel": [6, 22, "mid", 210, 65], "Stone Poke": [3, 24, "mid", 280, 55],
	"Shoulder Roll": [6, 20, "mid", 150, 60], "Tail Feint": [4, 22, "mid", 220, 80],
	"Skyhook": [3, 31, "mid", 200, 65], "Grass Sweep": [4, 25, "low", 220, 45],
	"Toe Crusher": [3, 24, "low", 200, 50], "Low Swipe": [3, 18, "low", 110, 25],
	"Monkey Leap": [5, 19, "mid", 200, 60], "Mountain Fall": [4, 24, "mid", 215, 105],
	"Two-Foot Stamp": [5, 20, "mid", 120, 60], "Tumbling Swing": [6, 24, "mid", 230, 75],
	"Vaulting Kick": [6, 26, "mid", 240, 90], "Baseball Slide": [8, 27, "low", 185, 50],
}


func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "shihou"]
	s = Strike.new(names)
	page = OWN
	air = OWN_AIR
	body = OWN_BODY
	super(t)
	_not_yet(t)


# Away and Kick is Perch, which is not in the game: it must not become a Scratch.
func _not_yet(t: Check) -> void:
	var k: Kit = s.k
	for case: Array in [[Kit.L | InputWord.KICK, "", "away K does nothing yet"],
			[InputWord.KICK, "Scratch", "a plain K still scratches"]]:
		k.reset()
		k.hold(int(case[0]))
		k.hold(0)
		t.equal(k.fighter(0).attack, case[1], case[2])
