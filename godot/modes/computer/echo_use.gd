# The computer and the stone copy: it guards or steps out of the way of the
# opponent's when it sees it strike. It casts its own only when that is safe and
# a strike of its own can then be repeated in reach, and it makes that strike.
# For fighters without one every answer here is "nothing".
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const EchoCast := preload("res://sim/echo_cast.gd")
const Fx := preload("res://sim/fx.gd")
const Actions := preload("res://sim/actions.gd")
const Reactions := preload("res://sim/reactions.gd")
const StoneEcho := preload("res://sim/stone_echo.gd")
const Relative := preload("res://modes/relative_words.gd")
const Mind := preload("res://modes/computer/mind.gd")

## Ticks between two thoughts of casting at a standing opponent.
const LOOK: int = 24
## Nearer than this to a standing opponent there is no time to cast.
const CAST_FROM: int = 40000
## How far ahead an opponent walking in is thought to keep coming.
const AHEAD: int = 60
## Kept in hand between a strike's reach and the opponent.
const MARGIN: int = 1000
## A press takes a few ticks to become a strike.
const PRESS: int = 5
const ENERGY_BUTTON: int = 3

var _mind: Mind
## The strike that was decided on, or empty: the copy's age as it began, on the
## copy's own clock, which stops as the fight does, then where it is and what it
## is. And the word against it.
var _strike_seen: Array = []
var _word: int = -1
## The distance at the last look, and its tick, or -1 before one.
var _was: int = 0
var _was_tick: int = -1
## Whether this fall of the opponent's has been thought about.
var _fallen: bool = false


func _init(mind: Mind) -> void:
	_mind = mind


func reset() -> void:
	_forget()
	_was_tick = -1
	_fallen = false


func _forget() -> void:
	_strike_seen = []
	_word = -1


## A word against the opponent's copy as it was last seen, or -1 for none.
func answer() -> int:
	var seen: Dictionary = _mind.sight.seen
	if seen.is_empty() or int(seen.echo_tick) == 0:
		_forget()
		return -1
	var move: Dictionary = _mind.theirs.moves[seen.echo_move]
	if int(seen.echo_long) != 0:
		move = move.long
	var along: int = int(seen.echo_tick) + _mind.tick - int(seen.tick)
	var dx: int = int(seen.echo_x) - int(_mind.me.x)
	var dz: int = int(seen.echo_z) - int(_mind.me.z)
	var far: int = _mind.theirs.span(move) + 4000
	if along >= int(move.start) + int(move.live) or dx * dx + dz * dz > far * far:
		return -1
	var which: Array = [int(seen.echo) - int(seen.echo_tick), seen.echo_x, seen.echo_z,
			seen.echo_move]
	if which != _strike_seen:
		_strike_seen = which
		_word = _decide(move)
	# One step is a press and no more.
	var word: int = _word
	if word == InputWord.UP or word == InputWord.DOWN:
		_word = 0
	return word


func _decide(move: Dictionary) -> int:
	var level: Dictionary = _mind.level
	var dice: Mind.Dice = _mind.dice
	if dice.chance(level.sidestep_percent) and move.kind == "vertical":
		return InputWord.UP if dice.chance(50) else InputWord.DOWN
	if not dice.chance(level.defend_percent):
		return -1
	var low: bool = (move.height == "low") == dice.chance(level.right_guard_percent)
	return InputWord.GUARD | InputWord.DOWN if low else InputWord.GUARD


## Casts when the bar pays, it is safe and the copy will have something to
## repeat, and returns whether it did.
func start() -> bool:
	var block: Dictionary = EchoCast.of(_mind.me, _mind.rules)
	# A level at 0 does not cast: it lost more than it gained by it.
	if block.is_empty() or int(_mind.level.echo_percent) == 0 or int(_mind.me.echo) != 0 \
			or int(_mind.me.energy) < int(block.cost) * int(_mind.rules.combat.energy_segment):
		return false
	var seen: Dictionary = _mind.sight.seen
	if Reactions.is_down(seen.action) or seen.action == Reactions.LAUNCHED:
		# Thought about once a fall.
		if _fallen or _down_for(seen) < int(block.cast_ticks) + int(block.rest_ticks) \
				or _strike(_mind.distance).is_empty():
			return false
		_fallen = true
	else:
		_fallen = false
		if _mind.tick % LOOK != 0:
			return false
		# Only the look just before says whether the opponent is coming in.
		var closing: int = maxi(_was - _mind.distance, 0) \
				if _was_tick >= 0 and _mind.tick - _was_tick == LOOK else 0
		_was = _mind.distance
		_was_tick = _mind.tick
		if _mind.distance < CAST_FROM or seen.action == Actions.RUN \
				or _strike(_mind.distance - closing * AHEAD / LOOK).is_empty():
			return false
	if not _mind.dice.chance(int(_mind.level.echo_percent)):
		return false
	_mind.hands.start({"direction": "away", "button": ENERGY_BUTTON})
	return true


## With its copy waiting for a strike: the press of one that reaches from the
## copy's place, 0 to hold still for it, or -1 for nothing to say.
func follow() -> int:
	var block: Dictionary = EchoCast.of(_mind.me, _mind.rules)
	if block.is_empty() or int(_mind.me.echo) == 0 or _mind.me.echo_move != "" \
			or int(_mind.me.echo) > int(block.last_ticks) - PRESS:
		return -1
	var seen: Dictionary = _mind.sight.seen
	var last: bool = int(_mind.me.echo) > int(block.last_ticks) - 2 * PRESS
	# One fallen or still flying is waited for, as long as there is time.
	if (Reactions.is_down(seen.action) and not seen.action in [Reactions.RISE, Reactions.SPRING]
			or seen.action == Reactions.LAUNCHED) and not last:
		return 0
	var dx: int = int(seen.x) - int(_mind.me.echo_x)
	var dz: int = int(seen.z) - int(_mind.me.echo_z)
	var move: Dictionary = _strike(Fx.isqrt(dx * dx + dz * dz))
	if move.is_empty():
		return 0
	_mind.hands.start(move)
	return _mind.hands.next(_mind.me, _mind.rules, _mind.tick)


# The quickest strike over with that the copy would reach this far with, or {}.
# The copy does not travel.
func _strike(far: int) -> Dictionary:
	var best: Dictionary = {}
	for move: Dictionary in _mind.mine.from(_mind.distance):
		if not move.kind in StoneEcho.STRIKES or int(move.cost) != 0 or move.direction == "run" \
				or int(move.reach) + int(_mind.rules.movement.body_radius) < far + MARGIN:
			continue
		if best.is_empty() or int(move.total) < int(best.total):
			best = move
	return best


# Ticks until the fallen opponent is up, if they lie their full time. None for
# one already on the way up.
func _down_for(seen: Dictionary) -> int:
	var combat: Dictionary = _mind.rules.combat
	var up: int = int(combat.lie_ticks) + int(combat.rise_ticks)
	var gone: int = int(seen.action_tick) + _mind.tick - int(seen.tick)
	match String(seen.action):
		Reactions.LAUNCHED:
			return up
		Reactions.FALL:
			return int(combat.fall_ticks) + up - gone
		Reactions.LIE:
			return up - gone
	return 0
