# The situation of one step, without any nodes: the state it starts from, what
# the dummy presses and what the player presses when shown how.
extends RefCounted

const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Rounds := preload("res://sim/rounds.gd")
const Relative := preload("res://modes/relative_words.gd")

const BITS: Dictionary = {"toward": Relative.TOWARD, "away": Relative.AWAY, "up": InputWord.UP,
	"down": InputWord.DOWN, "horizontal": InputWord.HORIZONTAL, "vertical": InputWord.VERTICAL,
	"kick": InputWord.KICK, "guard": InputWord.GUARD, "throw": InputWord.THROW,
	"jump": InputWord.JUMP, "energy": InputWord.ENERGY, "ultimate": InputWord.ULTIMATE}


## Outside the steps that teach them, Energy and Ultimate do nothing.
static func quiet(word_of_tick: int) -> int:
	return word_of_tick & ~(InputWord.ENERGY | InputWord.ULTIMATE)


## Attacking, or still taking what was done to it.
static func busy(fighter: Dictionary) -> bool:
	return fighter.attack != "" or Reactions.is_reaction(fighter.action)


## Anything still going on, so that the two are not to be moved yet.
static func going(state: Dictionary) -> bool:
	return busy(state.fighters[0]) or busy(state.fighters[1]) or int(state.scene_left) > 0 \
			or not (state.projectiles as Array).is_empty() or int(state.fighters[0].echo) != 0


## Whether they are no longer where the step needs them.
static func drifted(step: Dictionary, state: Dictionary, rules: Dictionary, by: int) -> bool:
	var me: Dictionary = state.fighters[0]
	var other: Dictionary = state.fighters[1]
	var apart: float = Vector2(int(other.x) - int(me.x), int(other.z) - int(me.z)).length()
	return step.get("lying", false) or absf(apart - gap(step, rules)) > by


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
	push_error("Stage: no fighter has a move called %s" % count[0])
	return int(count[1])


## The word as the step takes it.
static func taken(step: Dictionary, word_of_tick: int) -> int:
	return word_of_tick if step.get("energy", false) else quiet(word_of_tick)


## Call after every tick, in every phase. Left alone for a moment, the arena
## would hold the bar full, and no move would be seen to spend it.
static func hold_bar(step: Dictionary, state: Dictionary) -> void:
	if step.get("energy", false):
		state.fighters[0].calm = 0


## The bar as a step offers it, filled again once all is still. One that only hits
## fill is left as they filled it.
static func refill(step: Dictionary, state: Dictionary, rules: Dictionary) -> void:
	if step.has("energy") and not step.has("bar"):
		state.fighters[0].energy = int(rules.combat.energy_segment) * int(rules.combat.energy_segments)


## What a step keeps as it is while it waits, after each tick: the offer of the
## Final Stroke while nothing is pressed. True once a match ended in the step has
## closed, and it is to begin again.
static func tend(step: Dictionary, state: Dictionary, rules: Dictionary, idle: bool) -> bool:
	var me: Dictionary = state.fighters[0]
	# Lying lasts under a second, too short to read what to do: the player stays
	# down until they press something.
	if step.get("lying", false) and me.action == Reactions.LIE and idle:
		me.action_tick = 1
	if not step.get("offered", false) or int(state.scene_left) > 0:
		return false
	if state.phase != Rounds.FINISH:
		return true
	if idle:
		state.final_left = rules.combat.final_offer_ticks
	return false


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
	if step.has("energy"):
		state.fighters[0].energy = int(rules.combat.energy_segment) \
				* int(step.get("bar", rules.combat.energy_segments))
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
	if step.get("offered", false):
		_win(state, rules)
	return state


# The match as it stands after the winning strike, struck as any other.
static func _win(state: Dictionary, rules: Dictionary) -> void:
	var real: Dictionary = rules.duplicate()
	real.combat = (rules.combat as Dictionary).duplicate()
	real.combat.endless = 0
	state.phase = Rounds.FIGHT
	state.wins = [int(real.combat.rounds_to_win) - 1, 0]
	state.fighters[1].health = 1
	Attacks.begin(state.fighters[0], state.fighters[1], rules.fighters[0].by_input.H, true)
	for i: int in 200:
		if state.phase == Rounds.FINISH and int(state.freeze) == 0 and state.fighters[0].attack == "":
			return
		Match.advance(state, real, [0, 0])
