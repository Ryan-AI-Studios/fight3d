# Judges one step from what happens in the match: successes, misses and why.
# It only reads. A success counts only if no button the step does not use was
# pressed shortly before, so that pressing everything passes nothing.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Stage := preload("res://modes/lessons/stage.gd")
const Strikes := preload("res://modes/lessons/goals/strikes.gd")
const Moving := preload("res://modes/lessons/goals/moving.gd")
const Guarding := preload("res://modes/lessons/goals/guarding.gd")

const BUTTONS: int = InputWord.HORIZONTAL | InputWord.VERTICAL | InputWord.KICK \
		| InputWord.ENERGY | InputWord.THROW | InputWord.ULTIMATE | InputWord.GUARD | InputWord.JUMP
## Ticks a button the step does not use spoils what follows.
const SPOILED: int = 60
## A miss this soon after another is the same attempt, still being pressed.
const AGAIN: int = 90

var step: Dictionary
## This and what is public below are for the judges in goals/.
var rules: Dictionary
var done: int = 0
## The attack that came out, when it was not the one asked for.
var came: String = ""
var _missed_at: int = -1000
var _allowed: int = 0
var _dirty: int = 0
var word: int = 0
var tick: int = 0
## The moves that have hit in the combo now running.
var combo: Array[String] = []
## Whether this run of the combo or of the act has been counted or judged.
var counted: bool = false
var held_ticks: int = 0
var blocked_at: int = -1000
var pressed_at: Dictionary = {}
## The dummy's attack as it is avoided: within reach, and not yet touching.
var threat: String = ""
var moved_aside: bool = false


func _init(of_step: Dictionary, of_rules: Dictionary) -> void:
	step = of_step
	rules = of_rules
	for pair: Array in step.show:
		_allowed |= Stage.word(pair[0]) & BUTTONS
	_allowed |= Stage.word(step.get("allow", "")) & BUTTONS


func finished() -> bool:
	return done >= int(step.times)


## A new start of the same step: what was under way is forgotten, not the count.
func restart() -> void:
	combo.clear()
	counted = false
	held_ticks = 0
	blocked_at = -1000
	threat = ""
	pressed_at.clear()
	_missed_at = -1000


## The player's turn after being shown: presses made meanwhile spoil nothing.
func clean() -> void:
	_dirty = 0
	word = 0


## Once a tick, with the player's word and the state after it. Returns
## "success", why it failed ("far", "wrong", "early", "late", "height",
## "guarded", "running", "running_both"), or "" for nothing to say.
func observe(events: Array, state: Dictionary, now: int) -> String:
	tick += 1
	var pressed: int = now & ~word
	word = now
	for bit: int in InputWord.BUTTONS + [InputWord.GUARD, InputWord.JUMP]:
		if pressed & bit != 0:
			pressed_at[bit] = tick
	_dirty = SPOILED if pressed & BUTTONS & ~_allowed != 0 else maxi(_dirty - 1, 0)
	var result: String = _judge(events, state)
	# One attempt is one miss, however much of it goes wrong.
	if result != "" and result != "success":
		if tick - _missed_at < AGAIN:
			return ""
		_missed_at = tick
	if result == "success":
		if _dirty > 0 or finished():
			return ""
		done += 1
		# What the same attack or combo still does is no miss.
		_missed_at = tick
	return result


func _judge(events: Array, state: Dictionary) -> String:
	var goal: Dictionary = step.goal
	match String(goal.type):
		"hit":
			return Strikes.hit(self, events, state, goal)
		"event":
			return Strikes.told(self, events, state, goal)
		"combo":
			return Strikes.combined(self, events, state, goal)
		"act":
			return Moving.act(self, state, goal)
		"avoid":
			return Moving.avoid(self, events, state)
		"block":
			return Guarding.block(self, events, state, goal)
		"punish":
			return Guarding.punish(self, events, state)
		"escape":
			return Guarding.escape(self, events)
		"deflect":
			return Guarding.deflect(self, events)
	return ""
