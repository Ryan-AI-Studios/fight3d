# The computer opponent keeps to what a player could know and do: it is seeded,
# sees late, writes nothing and reads its moves from the data.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/computer_kit.gd")
const Match := preload("res://sim/match.gd")
const InputWord := preload("res://sim/input_word.gd")
const Replay := preload("res://session/replay.gd")
const StateHash := preload("res://session/state_hash.gd")
const Loader := preload("res://data/loader.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Hands := preload("res://modes/computer/hands.gd")
const Computer := preload("res://modes/computer/computer.gd")
const Relative := preload("res://modes/relative_words.gd")
const Intent := preload("res://sim/intent.gd")

const TICKS: int = 700


func run(t: Check) -> void:
	_levels(t)
	_seeded(t)
	_sees_late(t)
	_sides(t)
	_every_move(t)
	_no_names(t)
	_throws(t)
	_resets(t)
	_sides_swapped(t)


func _levels(t: Check) -> void:
	var loaded: Dictionary = Levels.load_all()
	t.equal(loaded.error, "", "the levels load")
	var delays: Array = Levels.NAMES.map(func(n: String) -> int: return loaded.levels[n].reaction_ticks)
	t.equal(delays, [26, 18, 13], "each level reacts after its own delay")
	for name: String in Levels.NAMES:
		t.ok(int(loaded.levels[name].defend_percent) < 100
				and int(loaded.levels[name].right_guard_percent) < 100, name + " can guard wrong")
	t.equal(loaded.levels.easy.chain_percent, 0, "easy does not chain")


# A match between two computers, as its words and final state.
static func _match(seed_value: int, names: Array[String] = ["itsuki", "itsuki"]) -> Dictionary:
	var kit := Kit.new(names)
	var log: Array = []
	var state: Dictionary = kit.play(kit.computer("hard", seed_value, 0),
			kit.computer("normal", seed_value + 1, 1), log)
	return {"rules": kit.rules, "log": log, "hash": StateHash.of(state), "kit": kit, "state": state}


func _seeded(t: Check) -> void:
	var first: Dictionary = _match(11)
	var again: Dictionary = _match(11)
	t.equal(again.hash, first.hash, "the same seed gives the same match")
	t.ok(again.log == first.log, "from the same words")
	t.ok(_match(12).log != first.log, "another seed gives another match")
	var replayed: Dictionary = Replay.play(first.rules, Match.new_state(first.rules), first.log)
	t.equal(StateHash.of(replayed), first.hash, "the words alone replay it")
	var empty: Dictionary = _match(11, ["shihou", "shihou"])
	t.ok(int(empty.state.clock) == 0 and empty.log.size() >= int(empty.rules.movement.round_ticks),
			"a fighter with no moves plays a round out")
	t.ok(empty.kit.used[0].is_empty() and empty.kit.used[1].is_empty(), "and no move begins")
	var one: Dictionary = _match(11, ["itsuki", "shihou"])
	t.ok(one.kit.landed[0] > 0, "one with moves hits one without")


# The states of a match, one before each tick.
static func _states(rules: Dictionary, log: Array) -> Array:
	var state: Dictionary = Match.new_state(rules)
	var result: Array = []
	for i: int in mini(log.size(), TICKS):
		result.append(state.duplicate(true))
		Match.advance(state, rules, log[i])
	return result


static func _answers(rules: Dictionary, level: String, states: Array) -> Array:
	var computer := Computer.new(rules, level, 5, 0)
	return states.map(func(state: Dictionary) -> int: return computer.word(state))


func _sees_late(t: Check) -> void:
	var game: Dictionary = _match(21)
	var rules: Dictionary = game.rules
	var states: Array = _states(rules, game.log)
	var hidden: Array = states.duplicate(true)
	for state: Dictionary in hidden:
		var other: Dictionary = state.fighters[1]
		other.word = InputWord.ALL
		other.held = 15
		other.buffers = [7, 7, 7, 7, 7, 7]
		other.queued = "nothing"
		other.presses = []
	for level: String in Levels.NAMES:
		var before: int = StateHash.of(states)
		var honest: Array = _answers(rules, level, states)
		t.equal(StateHash.of(states), before, level + " writes nothing into the state")
		t.ok(_answers(rules, level, hidden) == honest, level + " never reads the opponent's input")
		var delay: int = Levels.of(level).reaction_ticks
		var soonest: int = TICKS
		for from: int in [100, 250, 400]:
			var changed: Array = states.duplicate(true)
			for i: int in range(from, changed.size()):
				var other: Dictionary = changed[i].fighters[1]
				other.x = -int(other.x) + 30000
				other.action = "attack"
				other.attack = rules.fighters[1].by_input.values()[0]
				other.attack_tick = 1 + (i - from) % 20
				other.health = 1
			var told: Array = _answers(rules, level, changed)
			var differs: int = TICKS
			for i: int in states.size():
				if told[i] != honest[i]:
					differs = i
					break
			t.ok(differs >= from + delay, "%s acts on nothing newer than %d ticks: %d" % [level,
					delay, differs - from])
			soonest = mini(soonest, differs - from)
		t.ok(soonest < delay + 90, level + " does answer what it sees in time")


func _sides(t: Check) -> void:
	var kit := Kit.new()
	for who: int in 2:
		var computer := Computer.new(kit.rules, "hard", 3, who)
		var flipped := Computer.new(kit.rules, "hard", 3, who)
		var state: Dictionary = Match.new_state(kit.rules)
		var mirror: Dictionary = state.duplicate(true)
		for fighter: Dictionary in mirror.fighters:
			fighter.x = -int(fighter.x)
			fighter.facing = (2048 - int(fighter.facing)) & 4095
			fighter.side = -int(fighter.side)
			fighter.up_side = -int(fighter.up_side)
		var mirrored: bool = true
		var hits: int = 0
		for i: int in 600:
			var words: Array = [0, 0]
			var other: Array = [0, 0]
			words[who] = computer.word(state)
			other[who] = flipped.word(mirror)
			mirrored = mirrored and (i >= 90 or other[who] == Relative.mirrored(words[who], -1))
			for event: Dictionary in Match.advance(state, kit.rules, words):
				hits += int(event.kind == "hit" and event.who == who)
			Match.advance(mirror, kit.rules, other)
		t.ok(mirrored, "player %d plays the mirrored start mirrored" % (who + 1))
		t.ok(hits >= 3, "and hits a standing dummy as player %d: %d" % [who + 1, hits])
	var same := Kit.new()
	same.play(same.computer("normal", 8, 0), same.computer("normal", 8, 1))
	t.ok(same.landed[0] > 0 and same.landed[1] > 0, "two alike both hit each other")


# The presses it makes start each move the data names, from either side.
func _every_move(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	for who: int in 2:
		var missing: PackedStringArray = []
		for name: String in rules.fighters[who].by_input.values():
			var move: Dictionary = rules.fighters[who].moves[name]
			if move.direction == "air":
				continue
			var state: Dictionary = Match.new_state(rules)
			var me: Dictionary = state.fighters[who]
			var other: Dictionary = state.fighters[1 - who]
			var hands := Hands.new()
			var words: Array = [0, 0]
			# A step toward just before, which a plain attack must not take up.
			words[who] = Relative.to_screen(Relative.TOWARD, me, other, state.view)
			Match.advance(state, rules, words)
			for i: int in 60:
				var held: int = 0
				if move.direction == "run" and not hands.busy() and me.action != "run":
					held = Relative.TOWARD
				else:
					if not hands.busy():
						hands.start(move)
					held = hands.next(state.fighters[who], rules, state.tick)
				words[who] = Relative.to_screen(held, state.fighters[who], other, state.view)
				Match.advance(state, rules, words)
				me = state.fighters[who]
				if me.attack != "":
					break
			if me.attack != name:
				missing.append("%s gave %s" % [name, me.attack])
		t.equal(missing, PackedStringArray(), "player %d starts every move" % (who + 1))


# With every move renamed, the same words come out.
func _no_names(t: Check) -> void:
	var game: Dictionary = _match(31)
	var rules: Dictionary = game.rules.duplicate(true)
	var states: Array = _states(rules, game.log)
	for fighter: Dictionary in rules.fighters:
		var names: Dictionary = {}
		for name: String in fighter.moves:
			names[name] = "other " + name
		var moves: Dictionary = {}
		for name: String in fighter.moves:
			var move: Dictionary = fighter.moves[name]
			move.name = names[name]
			move.follow = move.follow.map(func(n: String) -> String: return names[n])
			moves[names[name]] = move
		fighter.moves = moves
		for input: String in fighter.by_input:
			fighter.by_input[input] = names[fighter.by_input[input]]
	var renamed: Array = states.duplicate(true)
	for state: Dictionary in renamed:
		for fighter: Dictionary in state.fighters:
			for key: String in ["attack", "queued"]:
				if fighter[key] != "":
					fighter[key] = "other " + fighter[key]
	t.ok(_answers(rules, "hard", renamed) == _answers(game.rules, "hard", states),
			"no move is named: renaming them all changes nothing")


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
