# The computer and a fighter's stances and timed presses. It is all read from the
# fighter's data, so for one without them every answer here is "nothing".
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")
const Reactions := preload("res://sim/reactions.gd")
const Throws := preload("res://sim/throws.gd")
const Relative := preload("res://modes/relative_words.gd")
const Mind := preload("res://modes/computer/mind.gd")

## Ticks between two thoughts of climbing or of rolling round.
const LOOK: int = 24
## Ticks after climbing before a move from up there is thought of, at the most.
const SETTLE: int = 18
## Further than this a roll would end short of the opponent's side.
const STEP_FROM: int = 30000
const BUTTON_KICK: int = 2

var _mind: Mind
var _hold: bool = false
var _keep: bool = false
var _strike_at: int = 0
## One throw of the dice for each window: 0 not thrown yet, 1 take it, -1 let be.
var _rhythm: int = 0
var _cancel: int = 0
## The incoming blow last thought about, as the sight counts them, and whether
## it is hopped from.
var _blow: int = -1
var _hop: bool = false


func _init(mind: Mind) -> void:
	_mind = mind


func reset() -> void:
	_hold = false
	_keep = false
	_strike_at = 0
	_rhythm = 0
	_cancel = 0
	_blow = -1


## Call as a move of its own begins: whether to hold the button and draw it out.
func began(move: Dictionary) -> void:
	_rhythm = 0
	_cancel = 0
	_hold = move.has("long") and _mind.dice.chance(_mind.level.long_percent)


## A word while attacking: the button held on, a timed second press or a climb
## out of a move that landed. 0 for none. frozen: time stands still.
func attacking(move: Dictionary, frozen: bool) -> int:
	var me: Dictionary = _mind.me
	if _hold and move.has("long") \
			and int(me.attack_tick) <= int(_mind.rules.fighters[_mind.who].long_staff.at_tick):
		return InputWord.BUTTONS[int(move.button)]
	_hold = false
	if int(me.rhythm) == 0:
		_rhythm = 0
	if int(me.opened) == 0:
		_cancel = 0
	if frozen:
		return 0
	if int(me.rhythm) > 0:
		if _rhythm == 0:
			_rhythm = 1 if _mind.dice.chance(_mind.level.chain_percent) else -1
		if _rhythm > 0 and int(me.word) & InputWord.VERTICAL == 0:
			return InputWord.VERTICAL
	if int(me.opened) != 0 and move.cancel == "perch":
		if _cancel == 0:
			_cancel = 1 if _mind.dice.chance(_mind.level.chain_percent) else -1
		if _cancel > 0 and int(me.word) & InputWord.KICK == 0:
			return Relative.AWAY | InputWord.KICK
	return 0


## A word on top of the weapon: a move that reaches, a way down, or nothing.
func perched() -> int:
	var me: Dictionary = _mind.me
	if not Perch.is_settled(me, _mind.rules):
		_strike_at = 0
		return 0
	# A blow that would knock it down is hopped from, if there is time. It does
	# not wait to have settled on a move of its own.
	var coming: Dictionary = _coming()
	if not coming.is_empty() and not Perch.misses(coming):
		if _blow != _mind.sight.serial:
			_blow = _mind.sight.serial
			_hop = _mind.dice.chance(_mind.level.defend_percent)
		if _hop:
			return InputWord.GUARD
	if _strike_at == 0:
		_strike_at = _mind.tick + _mind.dice.between(0, SETTLE)
	if _mind.tick < _strike_at:
		return 0
	var seen: Dictionary = _mind.sight.seen
	if Reactions.is_down(seen.action):
		return 0
	var found: Array[Dictionary] = []
	for move: Dictionary in _mind.mine.perched:
		if _mind.distance > _mind.mine.span(move) - 500 \
				or (seen.action == Reactions.LAUNCHED and move.kind != "kick"):
			continue
		found.append(move)
	if found.is_empty():
		return 0
	var chosen: Dictionary = found[_mind.dice.below(found.size())]
	var button: int = InputWord.BUTTONS[int(chosen.button)]
	if int(me.word) & button != 0:
		return 0
	_strike_at = 0
	return button


## A word while rolling round: Kick, held on to climb at the end.
func stepping() -> int:
	return InputWord.KICK if _keep else 0


## Starts a climb or a roll when there is a reason, and returns whether it did.
func start() -> bool:
	if _mind.tick % LOOK != 0 or _mind.opponent_down():
		return false
	var own: Dictionary = _mind.rules.fighters[_mind.who]
	if own.has("perch") and _under_fire() and _mind.distance < _mind.theirs.longest() + 8000 \
			and _mind.dice.chance(_mind.level.perch_percent):
		_mind.hands.start({"direction": "away", "button": BUTTON_KICK})
		return true
	if own.has("false_step") and _mind.distance < STEP_FROM \
			and _mind.dice.chance(_mind.level.step_percent):
		_keep = _mind.dice.chance(_mind.level.perch_percent)
		_mind.hands.start({"direction": "down_toward", "button": BUTTON_KICK})
		return true
	return false


# Whether what the opponent does of late would mostly pass under a climber.
func _under_fire() -> bool:
	if str(_mind.sight.seen.action) in [Throws.REACH, Throws.HOLD, Throws.TOSS]:
		return true
	var recent: Array[String] = _mind.sight.recent
	var under: int = recent.filter(func(name: String) -> bool:
		return Perch.misses(_mind.theirs.moves[name])).size()
	return under * 2 > recent.size()


# The opponent's move seen on its way, or {}.
func _coming() -> Dictionary:
	var seen: Dictionary = _mind.sight.seen
	if seen.attack == "":
		return {}
	var move: Dictionary = _mind.theirs.moves[seen.attack]
	if _mind.tick - _mind.sight.began >= int(move.start) \
			or _mind.distance > _mind.theirs.span(move) + 2000:
		return {}
	return move


## Whether the move would pass under the opponent as last seen.
static func passes_under(move: Dictionary, seen: Dictionary) -> bool:
	return str(seen.action) == Perch.ACTION and Perch.misses(move)
