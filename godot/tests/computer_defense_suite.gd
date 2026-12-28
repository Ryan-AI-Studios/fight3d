# The computer with throws and Deflect, between rounds and when the two change
# sides.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/computer_kit.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Computer := preload("res://modes/computer/computer.gd")
const Relative := preload("res://modes/relative_words.gd")
const Intent := preload("res://sim/intent.gd")


func run(t: Check) -> void:
	_throws(t)
	_resets(t)
	_sides_swapped(t)


# Held, it breaks a throw only once it has seen one, and no sooner than it can.
func _throws(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var delay: int = Levels.of("hard").reaction_ticks
	var pressed: Array[int] = [0, 0]
	var soon: int = 0
	for seed_value: int in 40:
		for seen: int in 2:
			var computer := Computer.new(rules, "hard", seed_value, 0)
			var state: Dictionary = Match.new_state(rules)
			state.fighters[0].action = "held"
			var broke: bool = false
			for tick: int in delay * 2 + 4:
				state.tick = tick
				state.fighters[0].action_tick = tick + 1
				# The reach begins after the computer is already held.
				if tick == delay and seen == 1:
					state.fighters[1].action = "throw"
				if computer.word(state) & InputWord.THROW != 0:
					broke = true
					soon += int(tick < delay * 2)
			pressed[seen] += int(broke)
	t.equal(pressed[0], 0, "no throw seen, none broken")
	t.equal(soon, 0, "none broken before the reach can have been seen")
	t.ok(pressed[1] > 10 and pressed[1] < 35, "a seen one is broken sometimes: %d of 40" % pressed[1])
	_held_throw(t, rules)
	_first_tick(t, rules)
	var easy := Kit.new()
	easy.series("easy", "hard", 6, 50)
	easy.series("easy", "easy", 4, 90)
	t.equal(easy.deflects[0], 0, "easy never Deflects, by accident either")


# With Throw still down, the one try is kept for the next tick.
func _held_throw(t: Check, rules: Dictionary) -> void:
	var computer := Computer.new(rules, "hard", 1, 0)
	var state: Dictionary = Match.new_state(rules)
	state.fighters[0].action = "held"
	state.fighters[1].action = "throw"
	state.fighters[0].word = InputWord.THROW
	computer.mind.look(state)
	var first: int = computer._throwing.escape()
	t.equal([first, computer._throwing._was_held], [0, false], "a held Throw spends no try")


# On tick 0 a guard only just seen is not yet one to throw at.
func _first_tick(t: Check, rules: Dictionary) -> void:
	var computer := Computer.new(rules, "hard", 1, 0)
	var state: Dictionary = Match.new_state(rules)
	state.fighters[1].action = "guard"
	state.fighters[1].x = 5000
	state.fighters[0].x = -5000
	computer.mind.look(state)
	t.equal(computer._throwing.reach(), -1, "no throw on the first tick of a guard")


# A new round finds nothing of the last one.
func _resets(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var used := Computer.new(rules, "hard", 4, 0)
	var state: Dictionary = Match.new_state(rules)
	var other := Computer.new(rules, "hard", 9, 1)
	for i: int in 900:
		Match.advance(state, rules, [used.word(state), other.word(state)])
	used._staggered = true
	used._neutral._braced = 90
	used._neutral._idle = 5
	used._defence._defend = true
	used._defence._sidestep = InputWord.UP
	used.reset()
	var fresh := Computer.new(rules, "hard", 4, 0)
	t.equal([used._staggered, used._neutral._braced, used._neutral._idle, used._defence._defend,
			used._defence._sidestep, used._defence._guard], [false, 0, fresh._neutral._idle, false, 0,
			fresh._defence._guard], "stagger, habits and defence are all forgotten")


# Toward held while the two change sides, then away: it is read as away.
func _sides_swapped(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var state: Dictionary = Match.new_state(rules)
	var wrong: int = 0
	for i: int in 40:
		if i == 10:
			for fighter: Dictionary in state.fighters:
				fighter.x = -int(fighter.x)
		var me: Dictionary = state.fighters[0]
		var meant: int = Relative.TOWARD if i < 20 else Relative.AWAY
		Match.advance(state, rules, [Relative.to_screen(meant, me, state.fighters[1], state.view), 0])
		# One tick may be spent letting go.
		var held: int = state.fighters[0].held
		wrong += int(i > 20 and (held & Intent.TOWARD != 0 or held & Intent.AWAY == 0))
	t.equal(wrong, 0, "ticks on which away was read as toward")
	_slips(t, rules)


# Walking in and then guarding must not come out as a Deflect.
func _slips(t: Check, rules: Dictionary) -> void:
	for case: Array in [[Relative.TOWARD, InputWord.GUARD, 1], [Relative.TOWARD, InputWord.GUARD, 0],
			[0, InputWord.GUARD | Relative.TOWARD, 1], [0, InputWord.GUARD | Relative.TOWARD, 0]]:
		var computer := Computer.new(rules, "easy", 2, 0)
		var state: Dictionary = Match.new_state(rules)
		var events: Array = []
		for i: int in 3:
			events.append_array(Match.advance(state, rules, [case[0], 0]))
		computer.mind.look(state)
		var word: int = computer._throwing.unslipped(case[1]) if case[2] == 1 else case[1]
		events.append_array(Match.advance(state, rules, [word, 0]))
		t.equal(events.any(func(e: Dictionary) -> bool: return e.kind == "deflect"), case[2] == 0,
				"guarding after %d stays a guard (%d)" % [case[0], case[2]])
