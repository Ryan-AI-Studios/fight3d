# One player against the computer, which takes player 2's place by producing that
# player's words and nothing else.
extends "res://modes/match_mode.gd"

const Computer := preload("res://modes/computer/computer.gd")
const Rounds := preload("res://sim/rounds.gd")

var level: String = "normal"
## Set before the scene starts for a match that can be played again. 0 picks one.
var seed_value: int = 0
var computer: Computer


func _init() -> void:
	solo = true


func _ready() -> void:
	super()
	if session == null:
		return
	if seed_value == 0:
		seed_value = int(Time.get_unix_time_from_system()) + Time.get_ticks_usec()
	computer = Computer.new(session.rules, level, seed_value, 1)
	hud.set_title(0, "%s  (you)" % session.rules.fighters[0].name)
	hud.set_title(1, "%s  (computer, %s)" % [session.rules.fighters[1].name, level])
	hud.set_speakers(["You", "The computer"])


# Only a round being fought is the computer's: a Jump of its own between rounds
# would start the next match by itself.
func _words() -> Array:
	var words: Array = super()
	if session.state.phase == Rounds.FIGHT:
		words[1] = computer.word(session.state)
	else:
		words[1] = 0
	return words


# Each new round is met with nothing of the last one.
func step(words: Array) -> void:
	var was: String = session.state.phase
	super(words)
	if session.state.phase == Rounds.OPENING and was != Rounds.OPENING:
		computer.reset()
