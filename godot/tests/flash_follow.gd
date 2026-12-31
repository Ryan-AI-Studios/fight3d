# A launcher and the blow that follows it in the air, as the rules let it: the
# attacker is played tick by tick, the same way to find the blow and to count it.
# Not a suite.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const Actions := preload("res://sim/actions.gd")
const InputWord := preload("res://sim/input_word.gd")
const Reactions := preload("res://sim/reactions.gd")

## [the launcher, the blow that follows]: after the first two nothing lands
## before he is nearly down, after the perch blows much sooner.
const CASES: Array[Array] = [
	["Skyhook", "Scratch Scratch"], ["Skyhook", "Lazy Swing"],
	["Rising Moon", "Heel"], ["Rising Moon", "First Wind"],
	["Root and Branch", "Dive Kick"], ["Root and Branch", "Circling Kick"],
	["Root and Branch", "Felled Tree"],
]
## The furthest into the launcher a follow-up is waited for.
const WAITS: int = 70

var by: int = 0
var follow: String = ""
var walks: bool = false
var wait: int = 0

var _clock: int = 0
var _ticks: int = 0
var _begun: bool = false


func _init(seat: int, move: String, walking: bool, after: int) -> void:
	by = seat
	follow = move
	walks = walking
	wait = after


## The attacker's word for this tick. Call with the state about to be stepped,
## after the launcher was begun in it; the follow-up is begun here.
func word(state: Dictionary, rules: Dictionary) -> int:
	var me: Dictionary = state.fighters[by]
	var them: Dictionary = state.fighters[1 - by]
	var frozen: bool = int(state.freeze) > 0
	if not frozen:
		_clock += 1
	_ticks += 1
	if them.action != Reactions.LAUNCHED:
		_clock = 0
		return 0
	var perched: bool = String(rules.fighters[me.who].moves[follow].get("input", "")).begins_with("perch")
	var out: int = 0
	# Cut short into Perch: away and Kick, pressed until it takes.
	if perched and int(me.perch) == 0 and me.attack != "" and _ticks % 2 == 0:
		out = (InputWord.LEFT if by == 0 else InputWord.RIGHT) | InputWord.KICK
	if _begun:
		return out
	if walks:
		out = InputWord.RIGHT if by == 0 else InputWord.LEFT
	if _clock >= wait and me.attack == "" and not frozen \
			and (int(me.perch) > 0 if perched else Actions.is_free(me.action)):
		Attacks.begin(me, them, follow, true)
		_begun = true
	return out


## The earliest and the latest way to land move after launcher, by the rules
## alone from start: [[walks, wait, ticks after the launch], the same], or empty.
static func find(rules: Dictionary, start: Dictionary, seat: int, launcher: String,
		move: String) -> Array:
	var ends: Array = []
	var perched: bool = String(rules.fighters[start.fighters[seat].who].moves[move].get("input", "")) \
			.begins_with("perch")
	for walking: bool in ([false] if perched else [false, true]):
		for after: int in WAITS:
			var since: int = _try(rules, start, launcher, new(seat, move, walking, after))
			if since < 0:
				continue
			if ends.is_empty():
				ends = [[walking, after, since], [walking, after, since]]
			elif since < int(ends[0][2]):
				ends[0] = [walking, after, since]
			elif since > int(ends[1][2]):
				ends[1] = [walking, after, since]
	return ends


# The ticks after the launch at which the second blow lands, or -1.
static func _try(rules: Dictionary, start: Dictionary, launcher: String, driver: RefCounted) -> int:
	var state: Dictionary = start.duplicate(true)
	var seat: int = driver.by
	Attacks.begin(state.fighters[seat], state.fighters[1 - seat], launcher, true)
	var launched: bool = false
	for i: int in 160:
		var words: Array = [0, 0]
		words[seat] = driver.word(state, rules)
		Match.advance(state, rules, words)
		var them: Dictionary = state.fighters[1 - seat]
		if int(them.air_hits) > 0:
			return int(them.down_since)
		if launched and them.action != Reactions.LAUNCHED:
			return -1
		launched = launched or them.action == Reactions.LAUNCHED
	return -1
