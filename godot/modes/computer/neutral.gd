# What the computer does when nothing is coming at it: it breathes, moves about,
# and walks in to where the move it has in mind can reach.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Defence := preload("res://modes/computer/defence.gd")
const Specials := preload("res://modes/computer/specials.gd")
const Relative := preload("res://modes/relative_words.gd")

enum Idle {CIRCLE_UP, CIRCLE_DOWN, BACK, CLOSE, STAND, GUARD, DUCK}

## Ticks without anyone being hurt after which it stops waiting.
const BORED: int = 240

var _mind: Mind
var _defence: Defence
## Ticks left to breathe. The move in mind is chosen once it reaches 0.
var _wait: int = 0
var _move: Dictionary = {}
var _engaged: int = 0
var _idle: int = Idle.STAND
var _idle_left: int = 0
## Ticks spent in a row waiting behind a guard for a known attack.
var _braced: int = 0


func _init(mind: Mind, defence: Defence) -> void:
	_mind = mind
	_defence = defence
	reset()


func reset() -> void:
	_move = {}
	_idle_left = 0
	_wait = _mind.dice.between(20, 50)


## Call after an attack: time to leave room.
func rest() -> void:
	_move = {}
	_idle_left = 0
	_wait = _mind.dice.between(_mind.level.wait_min, _mind.level.wait_max)
	brace()


## The guard met an attack, so it is worth holding on.
func blocked() -> void:
	_braced = 0


## After its own attack or a hit taken, a player often holds guard for a moment.
func brace() -> void:
	if _mind.distance < _mind.theirs.longest() \
			and _mind.dice.chance(_mind.level.habit_percent):
		_idle = Idle.DUCK if _mind.dice.chance(25) else Idle.GUARD
		_idle_left = _mind.dice.between(18, 40)
		_wait = maxi(_wait, _idle_left)


func word() -> int:
	var bored: bool = _mind.quiet() > BORED
	if _mind.opponent_down():
		return _pass_time(false)
	var expected: int = _defence.expected()
	# Waits out an attack it has learned, but not for ever.
	if expected >= 0 and not bored and _braced < 80:
		_braced += 1
		_wait = maxi(_wait - 1, 0)
		return expected
	_braced = 0 if expected < 0 or _braced >= 140 else _braced + 1
	if _wait > 0 and not bored:
		_wait -= 1
		return _pass_time(true)
	return _engage(bored)


func _engage(bored: bool) -> int:
	var special: int = Specials.throw_word(_mind)
	if special >= 0:
		return special
	special = Specials.energy_word(_mind)
	if special >= 0:
		return special
	_engaged += 1
	if _move.is_empty() or _engaged > 150:
		_engaged = 0
		var seen: Dictionary = _mind.sight.seen
		var guard: String = "stand" if seen.action == "guard" else \
				("duck" if seen.action == "duck" else "")
		if bored:
			# Nothing has landed for a while: go under or through the guard.
			guard = "duck" if seen.action == "duck" else "break"
		var careful: bool = _mind.dice.chance(_mind.level.careful_percent)
		_move = _mind.mine.choose(_mind.dice, _mind.distance, guard, careful and not bored,
				_mind.running())
		if _move.is_empty():
			return _pass_time(not bored)
	# A little short of the furthest it touches, and sometimes a little long.
	var reach: int = _mind.mine.span(_move) - _mind.dice.below(2) * 300 - 700
	if _mind.distance <= reach and (_move.direction != "run" or _mind.running()):
		_mind.hands.start(_move)
		_move = {}
		return _mind.hands.next(_mind.me, _mind.rules, _mind.tick)
	return Relative.TOWARD


# Something to do while waiting. Standing about is never chosen twice running.
func _pass_time(may_guard: bool) -> int:
	_idle_left -= 1
	var far: int = maxi(_mind.theirs.longest(), _mind.mine.longest())
	if _idle_left <= 0:
		var still: bool = _idle in [Idle.STAND, Idle.GUARD, Idle.DUCK]
		var near: bool = _mind.distance < far
		var guarding: int = int(_mind.level.habit_percent) if may_guard and near and not still else 0
		var weights: Array = [20, 20, 25 if near else 0, 10 if near else 80,
				0 if still else 20, guarding, guarding / 2]
		_idle = _mind.dice.weighted(weights)
		_idle_left = _mind.dice.between(12, 36)
	match _idle:
		Idle.CIRCLE_UP:
			return InputWord.UP
		Idle.CIRCLE_DOWN:
			return InputWord.DOWN
		Idle.BACK:
			return Relative.AWAY if _mind.distance < far + 6000 else 0
		Idle.CLOSE:
			return Relative.TOWARD if _mind.distance > 18000 else 0
		Idle.GUARD:
			return InputWord.GUARD
		Idle.DUCK:
			return InputWord.GUARD | InputWord.DOWN
	return 0
