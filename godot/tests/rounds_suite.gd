# The flow of a match: the opening, every way a round ends, the first to three,
# the extra round, the closing ticks and the rematch.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Match := preload("res://sim/match.gd")
const Session := preload("res://session/session.gd")
const StateHash := preload("res://session/state_hash.gd")
const InputWord := preload("res://sim/input_word.gd")

const H: int = InputWord.HORIZONTAL
const J: int = InputWord.JUMP
const T: int = InputWord.THROW

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_opening(t)
	_endings(t)
	_match(t)
	_closing(t)
	_rematch(t)
	_held(t)
	_rewound(t)


func _events(kind: String) -> Array:
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _now() -> Array:
	return [k.state.phase, k.state.round, k.state.wins[0], k.state.wins[1]]


# Plays out the closing of a round and the opening of the next.
func _next() -> void:
	while k.state.phase == "closing":
		k.hold(0, 0)
	while k.state.phase == "opening":
		k.hold(0, 0)


# Ends the round being fought: these healths, and the clock about to run out.
func _finish(first: int, second: int) -> void:
	k.fighter(0).health = first
	k.fighter(1).health = second
	k.state.clock = 1
	k.hold(0, 0)


func _opening(t: Check) -> void:
	k.reset()
	k.state = Match.opening_state(k.rules)
	var start: int = k.fighter(0).x
	k.hold(Kit.R | H, Kit.L | T, 89)
	t.equal([k.state.phase, k.fighter(0).x, k.fighter(0).action, k.fighter(1).action, k.state.clock],
			["opening", start, "idle", "idle", 3600], "no control for the first 89 ticks")
	k.hold(Kit.R, Kit.L)
	t.equal([k.state.phase, _events("round_start").size(), k.fighter(0).x], ["fight", 1, start],
			"the round starts on tick 90")
	k.hold(Kit.R, Kit.L)
	t.ok(int(k.fighter(0).x) > start, "and control with it")
	t.equal(int(k.rules.arena.start_distance), 30000, "300 cm apart")


# A knockout, a double knockout, more health at time and the same at time.
func _endings(t: Check) -> void:
	s.begin("Straight Cut", 15000)
	k.fighter(1).health = 1
	k.hold(0, 0, 20)
	t.equal(_now(), ["closing", 1, 1, 0], "a knockout takes the round")
	t.equal([k.fighter(1).health, _events("round_end").size()], [0, 1], "once")
	k.hold(0, 0, 60)
	t.ok(k.fighter(1).action in ["fall", "lie"], "the one knocked out falls and stays down")
	_next()
	t.equal(_now() + [k.fighter(0).health, k.fighter(1).health, k.state.clock],
			["fight", 2, 1, 0, 1000, 1000, 3600], "the next round starts fresh")
	t.equal([k.fighter(0).x, k.fighter(1).x], [-15000, 15000], "where the first did")
	# Both cuts land on the same tick.
	k.reset()
	s.apart(12000)
	k.fighter(0).health = 1
	k.fighter(1).health = 1
	k.hold(H, H)
	k.hold(0, 0, 30)
	t.equal(_now(), ["closing", 1, 1, 1], "a double knockout gives each a round")
	# With each side on two, both reach three, so there is another round.
	k.reset()
	s.apart(12000)
	k.state.wins = [2, 2]
	k.fighter(0).health = 1
	k.fighter(1).health = 1
	k.hold(H, H)
	k.hold(0, 0, 30)
	t.equal(_now(), ["closing", 1, 3, 3], "a double knockout at two rounds each")
	_next()
	t.equal(_now(), ["fight", 2, 3, 3], "and one more is played")
	_finish(500, 400)
	while k.state.phase == "closing":
		k.hold(0, 0)
	t.equal(_now(), ["over", 2, 4, 3], "which settles it")
	for case: Array in [[500, 400, 1, 0], [300, 400, 0, 1], [400, 400, 1, 1]]:
		k.reset()
		_finish(case[0], case[1])
		t.equal(_now(), ["closing", 1, case[2], case[3]], "time with %d against %d" % [case[0], case[1]])
	# A hit on the very last tick counts, and on the next it is too late.
	for spare: int in [0, -1]:
		s.begin("Straight Cut", 15000)
		k.fighter(1).health = 1000
		k.state.clock = 16 + spare
		k.hold(0, 0, 30)
		var damage: int = k.rules.fighters[0].moves["Straight Cut"].damage
		t.equal(k.fighter(1).health, 1000 - damage if spare == 0 else 1000,
				"a cut %d ticks after time" % -spare)


func _match(t: Check) -> void:
	# Three in a row.
	k.reset()
	for round_number: int in 3:
		_finish(1000, 0)
		if round_number < 2:
			_next()
	while k.state.phase == "closing":
		k.hold(0, 0)
	t.equal(_now(), ["over", 3, 3, 0], "first to three wins the match")
	# Level at two, then a double knockout: one more is played, and again.
	k.reset()
	for case: Array in [[1000, 0], [0, 1000], [1000, 0], [0, 1000], [0, 0]]:
		_finish(case[0], case[1])
		_next()
	t.equal(_now(), ["fight", 6, 3, 3], "both at three play one more")
	_finish(500, 500)
	_next()
	t.equal(_now(), ["fight", 7, 4, 4], "and another if that is drawn")
	_finish(400, 500)
	while k.state.phase == "closing":
		k.hold(0, 0)
	t.equal(_now(), ["over", 7, 4, 5], "until one is ahead")
	# A draw that takes only one side to three ends it.
	k.reset()
	for case: Array in [[1, 0], [1, 0], [0, 0]]:
		_finish(case[0], case[1])
		while k.state.phase == "closing":
			k.hold(0, 0)
		while k.state.phase == "opening":
			k.hold(0, 0)
	t.equal(_now(), ["over", 3, 3, 1], "three against one is over")


func _closing(t: Check) -> void:
	k.reset()
	s.apart(12000)
	_finish(500, 400)
	k.hold(H, H, 1)
	k.hold(0, 0, 40)
	k.hold(T, H, 1)
	k.hold(0, 0, 40)
	t.equal([k.fighter(0).health, k.fighter(1).health, _events("swing").size()], [500, 400, 0],
			"no input and no harm while a round closes")
	k.hold(0, 0, 67)
	t.equal(k.state.phase, "closing", "for 150 ticks")
	k.hold(0, 0)
	t.equal(k.state.phase, "opening", "and then the next opens")
	# Time running out during a hold: the health stands.
	for wait: int in [5, 11]:
		k.reset()
		s.apart(10000)
		k.hold(T)
		k.hold(0, 0, 16)
		k.state.clock = wait
		k.hold(0, 0, 60)
		t.equal([k.fighter(1).health, k.state.phase], [1000, "closing"],
				"no damage from a throw after time (%d)" % wait)


func _rematch(t: Check) -> void:
	k.reset()
	k.state.wins = [2, 0]
	_finish(1000, 0)
	# Held through the closing, Jump is not a new press.
	k.hold(J, 0, 200)
	t.equal(k.state.phase, "over", "a Jump held from before starts nothing")
	k.hold(H | T, H | InputWord.KICK)
	t.equal(k.state.phase, "over", "nor do attacks")
	k.hold(0, J)
	t.equal(_now(), ["opening", 1, 0, 0], "either player's fresh Jump starts again")
	t.equal([k.fighter(0).health, k.fighter(1).health, k.state.winner], [1000, 1000, -1], "clean")
	k.hold(0, J, 89)
	k.hold(0, J, 5)
	t.equal(k.fighter(1).y, 0, "and the press that did it makes nobody jump")
	# During the closing a press is too early.
	k.reset()
	k.state.wins = [2, 0]
	_finish(1000, 0)
	k.hold(J)
	k.hold(0, 0, 200)
	t.equal(k.state.phase, "over", "a press during the closing is not kept")


# What is held as a round begins does nothing until pressed again.
func _held(t: Check) -> void:
	for word: int in [J, H, T]:
		k.reset()
		k.state = Match.opening_state(k.rules)
		k.hold(word, 0, 90)
		for tick: int in 20:
			k.hold(word, 0)
			t.ok(k.fighter(0).action == "idle", "held %d through the opening, tick %d" % [word, tick])
		k.hold(0, 0)
		k.hold(word, 0)
		t.ok(k.fighter(0).action != "idle", "pressed again it works (%d)" % word)


# A rewind back over the end of a round and a reset ends in the same state.
func _rewound(t: Check) -> void:
	var start: Dictionary = Match.new_state(k.rules)
	start.clock = 4
	start.fighters[1].health = 900
	var straight := Session.new(k.rules, start)
	var late := Session.new(k.rules, start)
	for tick: int in 6:
		straight.advance([0, 0])
		late.advance([0, Session.UNKNOWN])
	for tick: int in 6:
		late.correct(tick, 1, 0)
	t.equal(StateHash.of(late.state), StateHash.of(straight.state), "the same without a rewind")
	late = Session.new(k.rules, start)
	for tick: int in 6:
		late.advance([Session.UNKNOWN, 0])
	late.correct(1, 0, H)
	straight = Session.new(k.rules, start)
	for tick: int in 6:
		straight.advance([0 if tick == 0 else H, 0])
	t.equal(StateHash.of(late.state), StateHash.of(straight.state),
			"a correction from before the round ended replays to the same state")
	# Across the end of the closing into a new round, and across a rematch.
	for case: Array in [["closing", [2, 0], 0], ["over", [3, 0], InputWord.JUMP]]:
		var from: Dictionary = Match.new_state(k.rules)
		from.phase = case[0]
		from.phase_ticks = 3
		from.wins = (case[1] as Array).duplicate()
		late = Session.new(k.rules, from)
		straight = Session.new(k.rules, from)
		for tick: int in 6:
			late.advance([Session.UNKNOWN, 0])
			straight.advance([case[2] if tick >= 2 else 0, 0])
		late.correct(2, 0, case[2]) if case[2] != 0 else late.correct(2, 0, H)
		if case[2] == 0:
			straight = Session.new(k.rules, from)
			for tick: int in 6:
				straight.advance([H if tick >= 2 else 0, 0])
		t.equal([late.state.phase, StateHash.of(late.state)],
				["opening", StateHash.of(straight.state)], "replayed across a new round (%s)" % case[0])
