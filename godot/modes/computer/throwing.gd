# The computer and throws: it reaches for someone who goes on guarding, and
# sometimes breaks a throw it has seen coming. It also keeps a guard from
# turning into a Deflect it did not mean.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Throws := preload("res://sim/throws.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Relative := preload("res://modes/relative_words.gd")

## Ticks of guarding seen before a throw is thought of, and between thoughts.
const GUARDED: int = 30
const AGAIN: int = 45
## Ticks a throw decided on is walked in for.
const PATIENCE: int = 60
## Short of the furthest a throw reaches.
const SHORT: int = 900

var _mind: Mind
var _until: int = -1
var _think_at: int = 0
var _was_held: bool = false


func _init(mind: Mind) -> void:
	_mind = mind


func reset() -> void:
	_until = -1
	_think_at = 0
	_was_held = false


## A word while held: Throw, if it saw the reach and chooses to break it.
func escape() -> int:
	var held: bool = _mind.me.action == Throws.HELD
	if not held:
		_was_held = false
		return 0
	var seen: String = str(_mind.sight.seen.action)
	if _was_held or not (seen in [Throws.REACH, Throws.HOLD, Throws.TOSS]):
		return 0
	# Throw still down would not be a new press: try on the next tick.
	if int(_mind.me.word) & InputWord.THROW != 0:
		return 0
	_was_held = true
	return InputWord.THROW if _mind.dice.chance(_mind.level.break_percent) else 0


## A word toward a throw, or -1 when none is being tried.
func reach() -> int:
	var from: int = _mind.sight.guarding_from
	# No throw reaches up to a climber.
	if from < 0 or str(_mind.sight.seen.action) == "perch":
		_until = -1
		return -1
	if _until < _mind.tick:
		if _mind.tick < _think_at or _mind.tick - from < GUARDED \
				or _mind.distance > _mind.mine.longest():
			return -1
		_think_at = _mind.tick + AGAIN
		if not _mind.dice.chance(_mind.level.throw_percent):
			return -1
		_until = _mind.tick + PATIENCE
	var near: int = int(_mind.rules.combat.throw_reach) + int(_mind.rules.movement.body_radius)
	if _mind.distance > near - SHORT:
		return Relative.TOWARD
	if int(_mind.me.word) & InputWord.THROW != 0:
		return 0
	_until = -1
	return InputWord.THROW


## The word without its Guard if, as pressed now, it would Deflect: toward and
## Guard meant as walking and guarding, a few ticks apart, make one.
func unslipped(word: int) -> int:
	if word & InputWord.GUARD == 0:
		return word
	var me: Dictionary = _mind.me
	var toward_new: bool = word & Relative.TOWARD != 0 and int(me.held) & Intent.TOWARD == 0
	if toward_new:
		return word & ~InputWord.GUARD
	if int(me.word) & InputWord.GUARD == 0:
		var window: int = _mind.rules.movement.deflect_guard_ticks
		for press: Dictionary in me.presses:
			if int(press["new"]) & Intent.TOWARD != 0 and _mind.tick + 1 - int(press.at) <= window:
				return word & ~InputWord.GUARD
	return word
