# Opponents that only do one thing. Not a suite.
extends RefCounted

const Loader := preload("res://data/loader.gd")
const InputWord := preload("res://sim/input_word.gd")
const Actions := preload("res://sim/actions.gd")
const Relative := preload("res://modes/relative_words.gd")
const Hands := preload("res://modes/computer/hands.gd")


static func move_names() -> Array:
	return Loader.load_rules().rules.fighters[0].by_input.values()


## Presses one move again and again, as soon as it can be pressed again. late
## waits that many ticks before the first press.
static func repeat(rules: Dictionary, who: int, name: String, late: int = 0) -> Callable:
	var move: Dictionary = rules.fighters[who].moves[name]
	var count: Array[int] = [-late]
	return func(state: Dictionary) -> int:
		var me: Dictionary = state.fighters[who]
		count[0] += 1
		if count[0] <= 0:
			return 0
		var button: int = InputWord.BUTTONS[move.button]
		var word: int = button | int(Hands.HOLDS.get(move.direction, 0))
		if move.direction == "run":
			# Runs in first, then presses.
			word = Relative.TOWARD
			if me.action == Actions.RUN and count[0] % 2 == 0:
				word |= button
		elif move.direction == "air":
			word = button if me.action == Actions.AIR and count[0] % 2 == 0 else 0
			if Actions.is_free(me.action) and count[0] % 2 == 0:
				word = InputWord.JUMP
		elif count[0] % 2 == 0:
			word = 0
		return Relative.to_screen(word, me, state.fighters[1 - who], state.view)


## Holds a standing guard for the whole round.
static func blocker() -> Callable:
	return func(_state: Dictionary) -> int:
		return InputWord.GUARD
