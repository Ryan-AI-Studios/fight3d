# The situation of one step, without any nodes: the state it starts from, what
# the dummy presses and what the player presses when shown how.
extends RefCounted

const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Reactions := preload("res://sim/reactions.gd")
const Relative := preload("res://modes/relative_words.gd")

const BITS: Dictionary = {"toward": Relative.TOWARD, "away": Relative.AWAY, "up": InputWord.UP,
	"down": InputWord.DOWN, "horizontal": InputWord.HORIZONTAL, "vertical": InputWord.VERTICAL,
	"kick": InputWord.KICK, "guard": InputWord.GUARD, "throw": InputWord.THROW,
	"jump": InputWord.JUMP}


## Energy and Ultimate are in no Lesson yet, so a press of either does nothing.
static func quiet(word_of_tick: int) -> int:
	return word_of_tick & ~(InputWord.ENERGY | InputWord.ULTIMATE)


## Attacking, or still taking what was done to it.
static func busy(fighter: Dictionary) -> bool:
	return fighter.attack != "" or Reactions.is_reaction(fighter.action)


## How far apart the two begin: a gap, or a move's reach and so much more.
static func gap(step: Dictionary, rules: Dictionary) -> int:
	if not step.has("reach"):
		return step.gap
	return int(rules.fighters[0].moves[step.reach[0]].reach) + int(rules.movement.body_radius) \
			+ int(step.reach[1])


static func _ticks(count: Variant, rules: Dictionary) -> int:
	if not count is Array:
		return count
	for fighter: Dictionary in rules.fighters:
		if (fighter.moves as Dictionary).has(count[0]):
			return int(fighter.moves[count[0]].start) + int(count[1])
	return int(count[1])


## A relative word from names, such as "toward guard".
static func word(names: String) -> int:
	var result: int = 0
	for name: String in names.split(" ", false):
		result |= int(BITS[name])
	return result


## One relative word for each tick of [names, ticks] pairs.
static func frames(pairs: Array, rules: Dictionary = {}) -> Array[int]:
	var result: Array[int] = []
	for pair: Array in pairs:
		for i: int in _ticks(pair[1], rules):
			result.append(word(pair[0]))
	return result


static func start(step: Dictionary, rules: Dictionary) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var apart: int = gap(step, rules)
	var half: int = apart >> 1
	state.fighters[0].x = -half
	state.fighters[1].x = apart - half
	if step.get("lying", false):
		state.fighters[0].action = Reactions.LIE
		state.fighters[0].action_tick = 1
		# As struck down, and the fall itself over.
		Reactions.put_down(state.fighters[0], Reactions.STRIKE, state.view)
		state.fighters[0].down_ticks = int(rules.combat.fall_ticks)
	return state
