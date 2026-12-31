# Answers attacks the computer has seen: guard, duck or sidestep them, and hit
# back when the opponent is left open.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Reactions := preload("res://sim/reactions.gd")
const Intent := preload("res://sim/intent.gd")
const Relative := preload("res://modes/relative_words.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Choices := preload("res://modes/computer/choices.gd")
const Stances := preload("res://modes/computer/stances.gd")

const GUARD: int = InputWord.GUARD
const DUCKING: int = InputWord.GUARD | InputWord.DOWN
## Ticks before the hit that a Deflect is pressed, at the most.
const DEFLECT_LEAD: int = 6

var _mind: Mind
var _serial: int = 0
var _defend: bool = false
var _low: bool = false
var _sidestep: int = 0
var _deflect: bool = false
var _climb: bool = false
## Set on the tick a Deflect is pressed on purpose.
var deflecting: bool = false
var _stepped: bool = false
## Until this tick nothing is pressed, or a tap would turn into circling.
var _still_until: int = 0
var _punish: bool = false
var _learned: bool = false
## Attacks seen so often that they are known, and whether that was taken in.
var _known: Dictionary = {}
var _notice_at: int = 0
var _guard_until: int = 0
var _guard: int = GUARD
## The guard that last met an attack, held for as long as it has to be.
var _blocked_serial: int = 0


func _init(mind: Mind) -> void:
	_mind = mind


func reset() -> void:
	_serial = 0
	_defend = false
	_low = false
	_sidestep = 0
	_deflect = false
	_climb = false
	deflecting = false
	_stepped = false
	_still_until = 0
	_punish = false
	_learned = false
	_known.clear()
	_notice_at = 0
	_guard_until = 0
	_guard = GUARD
	_blocked_serial = 0


## Call once in every tick. Each new attack seen is decided on once.
func consider() -> void:
	var sight: Mind.Sight = _mind.sight
	if sight.serial == _serial:
		return
	_serial = sight.serial
	var level: Dictionary = _mind.level
	var dice: Mind.Dice = _mind.dice
	var move: Dictionary = _mind.theirs.moves[sight.recent.back()]
	# The same attack over and over is expected, not only seen.
	var name: String = sight.recent.back()
	if sight.repeats() >= 3 and not _known.get(name, false):
		_known[name] = dice.chance(level.learn_percent)
	_learned = sight.repeats() >= 3 and _known.get(name, false)
	# The next of a string is guarded as readily as the one before it.
	var string: bool = sight.recent.size() > 1 \
			and (_mind.theirs.moves[sight.recent[-2]].follow as Array).has(name)
	_defend = _learned or (string and _defend) or dice.chance(level.defend_percent)
	var right: bool = _learned or dice.chance(level.right_guard_percent)
	if move.height == "high":
		# Ducking under it leaves the opponent open.
		_low = _learned or dice.chance(35)
	else:
		_low = (move.height == "low") == right
	_sidestep = 0
	_stepped = false
	if dice.chance(level.sidestep_percent):
		_sidestep = InputWord.UP if dice.chance(50) else InputWord.DOWN
	_punish = dice.chance(level.punish_percent)
	_deflect = int(level.deflect_percent) > 0 and dice.chance(level.deflect_percent)
	_climb = not _mind.mine.perched.is_empty() and dice.chance(level.perch_percent)
	_notice_at = _mind.tick + (0 if _learned else dice.below(int(level.slow_ticks) + 1))


# The attack seen, how far along it must be by now, or {}.
func _attack() -> Dictionary:
	var sight: Mind.Sight = _mind.sight
	if sight.seen.attack == "" or _mind.tick < _notice_at:
		return {}
	var move: Dictionary = _mind.theirs.moves[sight.seen.attack]
	# A staff seen to have grown is reckoned with at its new length.
	return move.long if int(sight.seen.long) != 0 else move


func _along() -> int:
	return _mind.tick - _mind.sight.began


func _in_reach(move: Dictionary) -> bool:
	return _mind.distance <= _mind.theirs.span(move) + 4000


## Ticks until the attack seen lands, or -1 when none that reaches is coming.
func lands_in() -> int:
	var move: Dictionary = _attack()
	if move.is_empty() or _along() >= int(move.start) + int(move.live) or not _in_reach(move):
		return -1
	return maxi(int(move.start) - _along(), 0)


## A word against what is coming, or -1 when there is nothing to answer.
func answer() -> int:
	deflecting = false
	if _mind.tick <= _still_until:
		return 0
	var move: Dictionary = _attack()
	if not move.is_empty() and _along() < int(move.start) + int(move.live) and _in_reach(move):
		for choice: Dictionary in Choices.DEFENCE:
			if (choice.against as Array).has(move.kind) and int(move.start) - _along() >= choice.ticks:
				var word: int = _word_for(choice.id, move)
				if word >= 0:
					return word
	if _mind.tick < _guard_until:
		return _guard
	return -1


# The word for one row of the defence table, or -1 when it was not chosen.
func _word_for(id: String, move: Dictionary) -> int:
	if id == "perch" and _climb and move.height != "low" \
			and int(_mind.me.held) & Intent.AWAY == 0 and int(_mind.me.word) & InputWord.KICK == 0:
		_climb = false
		_still_until = _mind.tick + 14
		return Relative.AWAY | InputWord.KICK
	if id == "leave_lane" and _sidestep != 0:
		# A step before the aim locks is followed: stands and watches until then.
		if _along() <= int(move.start) - int(_mind.rules.combat.beam_lock_ticks):
			return 0
		id = "sidestep"
	if id == "sidestep" and _sidestep != 0:
		var word: int = _sidestep
		# One tick of up or down is a dash, then nothing to do but watch.
		_sidestep = 0
		_stepped = true
		_still_until = _mind.tick + 8
		return word
	if id == "deflect" and _deflect and not _stepped:
		# Waits with toward let go, so that it counts as a new press. A Guard
		# already held may stay: the new toward beside it is still a Deflect.
		if int(move.start) - _along() > DEFLECT_LEAD or int(_mind.me.held) & Intent.TOWARD != 0:
			return 0
		_deflect = false
		deflecting = true
		_still_until = _mind.tick + 1
		return Relative.TOWARD | GUARD
	if id == "guard" and _defend and not _stepped:
		_guard = DUCKING if _low else GUARD
		_guard_until = _mind.tick + int(move.start) + int(move.live) - _along() + 2
		return _guard
	return -1


## A move that lands before the opponent can act again, or {}.
func opening() -> Dictionary:
	var seen: Dictionary = _mind.sight.seen
	if not (_punish or _learned):
		return {}
	var move: Dictionary = _attack()
	var ticks: int = 0
	# A move seen to be followed up may already be cut short by the next.
	if not move.is_empty() and _along() >= int(move.start) + int(move.live) \
			and not _strings_on(move.name):
		ticks = int(move.total) - _along()
		if _learned:
			# A known attack that just missed is also beaten to its next repeat.
			ticks += int(move.start) - 2
	elif seen.action == Reactions.LAUNCHED:
		ticks = 20
	if ticks <= 0:
		return {}
	var found: Dictionary = _mind.mine.answer(_mind.dice, _mind.distance, _mind.near, ticks, _mind.running())
	if not found.is_empty() and Stances.passes_under(found, seen):
		return {}
	if not found.is_empty():
		_punish = false
		_learned = false
	return found


# Whether the opponent has been seen to follow this attack with another.
func _strings_on(name: String) -> bool:
	for next: String in _mind.theirs.moves[name].follow:
		if _mind.sight.recent.has(next):
			return true
	return false


## Once for each block, near the end of it: the move to answer with, or {}.
## A move the computer has learned can also be beaten to its next repeat.
func after_block() -> Dictionary:
	var sight: Mind.Sight = _mind.sight
	var me: Dictionary = _mind.me
	if int(me.stun) - int(me.action_tick) > 3 or _blocked_serial == sight.serial \
			or sight.recent.is_empty():
		return {}
	# An attack seen that has yet to land is not the one blocked: it is still coming.
	var coming: Dictionary = _attack()
	if not coming.is_empty() and _along() < int(coming.start):
		return {}
	_blocked_serial = sight.serial
	if not (_punish or _learned) or _strings_on(sight.recent.back()):
		return {}
	var move: Dictionary = _mind.theirs.moves[sight.recent.back()]
	# How many ticks sooner than the opponent this fighter is free.
	var ahead: int = int(move.live) - 1 + int(move.rest) - int(move.block_stun)
	var ticks: int = ahead
	if _learned:
		ticks = ahead + int(move.start) - 2
	var found: Dictionary = _mind.mine.answer(_mind.dice, _mind.distance, _mind.near, ticks, false)
	if not found.is_empty():
		_guard_until = 0
	return found


## While held by a block or a hit: keep the guard up for what may follow.
func hold() -> int:
	var move: Dictionary = _attack()
	if _defend and not move.is_empty() and _along() < int(move.start) + int(move.live):
		_guard = DUCKING if _low else GUARD
	return _guard


## The guard an expected attack calls for, or -1 when none is expected.
func expected() -> int:
	var sight: Mind.Sight = _mind.sight
	if not _learned or sight.recent.is_empty():
		return -1
	var move: Dictionary = _mind.theirs.moves[sight.recent.back()]
	if _mind.distance > _mind.theirs.span(move) + 1000:
		return -1
	return DUCKING if _low else GUARD
