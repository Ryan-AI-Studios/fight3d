# The flow of a match: rounds open, are fought and close, the first to take
# enough of them wins, and Jump starts the next match.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Events := preload("res://sim/events.gd")

const OPENING: String = "opening"
const FIGHT: String = "fight"
const CLOSING: String = "closing"
const OVER: String = "over"
## Who took a round, when not one player or the other.
const NOBODY: int = -1
const BOTH: int = 2


static func is_fighting(state: Dictionary) -> bool:
	return state.phase == FIGHT


## Call at the end of every tick, frozen ones too. inputs are the raw words, and
## fresh builds a fighter as a round starts it.
static func advance(state: Dictionary, rules: Dictionary, inputs: Array, fresh: Callable,
		tick: int, events: Array) -> void:
	var combat: Dictionary = rules.combat
	var pressed: int = 0
	for i: int in 2:
		var word: int = InputWord.clean(inputs[i])
		pressed |= word & ~int(state.last_inputs[i])
		state.last_inputs[i] = word
	match String(state.phase):
		OPENING:
			state.phase_ticks = int(state.phase_ticks) - 1
			if int(state.phase_ticks) <= 0:
				state.phase = FIGHT
				# What is held as the round begins is not a new press.
				for i: int in 2:
					state.fighters[i].word = state.last_inputs[i]
				Events.emit(events, tick, "round_start", 0, [0, 0, 0])
		FIGHT:
			var winner: int = _decided(state)
			if winner != NOBODY:
				_close(state, combat, winner, tick, events)
		CLOSING:
			state.phase_ticks = int(state.phase_ticks) - 1
			if int(state.phase_ticks) <= 0:
				var wins: Array = state.wins
				# Level on enough rounds, one more is played.
				if maxi(wins[0], wins[1]) >= int(combat.rounds_to_win) and wins[0] != wins[1]:
					state.phase = OVER
				else:
					state.round = int(state.round) + 1
					_reset(state, rules, fresh)
		OVER:
			if pressed & InputWord.JUMP != 0:
				state.round = 1
				state.wins = [0, 0]
				_reset(state, rules, fresh)


# NOBODY while the round goes on: it ends at no health or no time, and level
# health, a double knockout among them, goes to both.
static func _decided(state: Dictionary) -> int:
	var first: int = state.fighters[0].health
	var second: int = state.fighters[1].health
	if first > 0 and second > 0 and int(state.clock) > 0:
		return NOBODY
	if first == second:
		return BOTH
	return 0 if first > second else 1


# Anything that must happen between the last hit and the closing belongs here.
static func _close(state: Dictionary, combat: Dictionary, winner: int, tick: int,
		events: Array) -> void:
	for i: int in 2:
		if winner == i or winner == BOTH:
			state.wins[i] = int(state.wins[i]) + 1
	state.winner = winner
	state.phase = CLOSING
	state.phase_ticks = combat.round_close_ticks
	Events.emit(events, tick, "round_end", winner, [0, 0, 0])


static func _reset(state: Dictionary, rules: Dictionary, fresh: Callable) -> void:
	var half: int = int(rules.arena.start_distance) >> 1
	var fighters: Array = []
	for old: Dictionary in state.fighters:
		# Each back where they began, whichever order they are listed in.
		var side: int = 1 if int(old.who) == 0 else -1
		fighters.append(fresh.call(rules, int(old.who), -half * side, side))
	state.fighters = fighters
	state.clock = int(rules.movement.round_ticks)
	state.view = 0
	state.view_turn = 0
	state.freeze = 0
	state.winner = NOBODY
	state.phase = OPENING
	state.phase_ticks = rules.combat.round_open_ticks
