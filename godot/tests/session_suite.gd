# Late inputs rewind to the same match, and replay files reproduce it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Match := preload("res://sim/match.gd")
const Session := preload("res://session/session.gd")
const Replay := preload("res://session/replay.gd")
const StateHash := preload("res://session/state_hash.gd")

const TICKS: int = 3000
const FILE: String = "user://replay_test.json"

var k := Kit.new()
var _words: Array = []
var _hashes: Array[int] = []
var _events: Array = []


func run(t: Check) -> void:
	_record(t)
	_late(t)
	_window(t)
	_replay(t)
	_start_states(t)
	_hashable(t)


func _record(t: Check) -> void:
	k.seed_with(43)
	k.reset()
	var state: Dictionary = k.state
	for tick: int in TICKS:
		var words: Array = [k.fight_word(0), k.fight_word(1)]
		_words.append(words)
		_hashes.append(StateHash.of(state))
		_events.append_array(Match.advance(state, k.rules, words))
	_hashes.append(StateHash.of(state))
	t.ok(_events.size() > 100, "the clean match made %d events" % _events.size())
	for kind: String in ["hit", "block", "launch", "knockdown"]:
		t.ok(_events.any(func(e: Dictionary) -> bool: return e.kind == kind),
				"the clean match had a " + kind)


# Every input of player 2, and some of player 1, arrives late, so that each
# correction replays 4 to 8 ticks: the whole history at the most.
func _late(t: Check) -> void:
	k.seed_with(77)
	var session := Session.new(k.rules)
	var due: Dictionary = {}
	var confirmed: Array = []
	var wrong: int = 0
	var depths: Array[int] = []
	var closing: int = 0
	var refused: int = 0
	var bad_states: int = 0
	for tick: int in TICKS + 8:
		if tick < TICKS:
			var late_first: bool = k.next(4) == 0
			var given: Array = [Session.UNKNOWN if late_first else int(_words[tick][0]), Session.UNKNOWN]
			for player: int in 2:
				if given[player] == Session.UNKNOWN:
					var when: int = tick + 3 + k.next(5)
					due.get_or_add(when, []).append([tick, player])
			session.advance(given)
			refused += int(session.state.tick != tick + 1)
		# Past the end nothing advances, and the last inputs still arrive.
		for late: Array in due.get(tick, []):
			var at: int = late[0]
			var player: int = late[1]
			var guess: int = -1
			for frame: Dictionary in session._frames:
				if frame.state.tick == at:
					guess = frame.words[player]
			var replayed: int = session.correct(at, player, _words[at][player])
			refused += int(replayed < 0)
			if guess != int(_words[at][player]):
				wrong += 1
				# Once the match has stopped, the last corrections are shallower.
				if tick < TICKS:
					depths.append(replayed)
				else:
					closing += 1
				refused += int(replayed != int(session.state.tick) - at)
		confirmed.append_array(session.take_confirmed())
		for frame: Dictionary in session._frames:
			var at: int = frame.state.tick
			if at <= session.confirmed_tick:
				bad_states += int(StateHash.of(frame.state) != _hashes[at])
	t.equal(refused, 0, "advances and corrections that did not happen as asked")
	t.ok(wrong > 100, "%d predictions were wrong" % wrong)
	t.ok(depths.min() == 4 and depths.max() == 8,
			"rewinds replayed %d to %d ticks, then %d at the end" % [depths.min(), depths.max(), closing])
	t.equal([session.state.tick, session.confirmed_tick], [TICKS, TICKS], "every tick was reached")
	t.equal(bad_states, 0, "confirmed states that differ from the clean run")
	t.equal(StateHash.of(session.state), _hashes[TICKS], "final state")
	t.equal(confirmed.size(), _events.size(), "confirmed event count")
	t.ok(confirmed == _events, "confirmed events match the clean run, each once")
	t.ok(session.confirmed_inputs == _words, "confirmed inputs match")


func _window(t: Check) -> void:
	var session := Session.new(k.rules)
	for tick: int in 8:
		session.advance([Kit.R if tick == 0 else Session.UNKNOWN, Session.UNKNOWN])
	t.equal(session.state.tick, 8, "predicts 8 ticks")
	t.ok(not session.can_advance(), "but no further")
	t.equal(session.advance([0, 0]), [], "a refused tick has no events")
	t.equal(session.state.tick, 8, "and does not advance")
	t.equal(session.state.fighters[0].action, "step", "the last input is repeated as the guess")
	t.equal(session.take_confirmed(), [], "nothing is confirmed on a guess")
	t.equal(session.correct(0, 1, 0), 0, "a right guess replays nothing")
	t.equal(session.confirmed_tick, 1, "and confirms the tick")
	t.equal(session.correct(0, 1, 0), -1, "an input cannot be given twice")
	t.ok(session.can_advance(), "then the match goes on")


func _replay(t: Check) -> void:
	var start: Dictionary = Match.new_state(k.rules)
	t.equal(Replay.save(FILE, k.rules, start, _words), "", "saves")
	var loaded: Dictionary = Replay.load_file(FILE, k.rules)
	t.equal(loaded.error, "", "loads")
	t.equal(loaded.start, start, "with the same whole numbers in the start state")
	t.ok(Check.same(loaded.inputs, _words), "and in the inputs")
	t.ok(StateHash.of(k.rules) >= 0 and StateHash.of(k.rules) <= 0xFFFFFFFF,
			"the data hash is 32 bits, well inside what JSON holds exactly")
	var played: Dictionary = Replay.play(k.rules, loaded.start, loaded.inputs)
	t.equal(StateHash.of(played), _hashes[TICKS], "replay reproduces the match")
	var changed: Dictionary = k.rules.duplicate(true)
	changed.movement.run_toward_speed += 1
	t.ok("different game data" in Replay.load_file(FILE, changed).error, "other data is refused")
	var text: String = FileAccess.get_file_as_string(FILE)
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text.replace("\"version\":1", "\"version\":2"))
	t.ok("version" in Replay.load_file(FILE, k.rules).error, "another version is refused")
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text.replace("\"inputs\":[[", "\"inputs\":[[1],["))
	t.ok("damaged" in Replay.load_file(FILE, k.rules).error, "a broken input list is refused")
	FileAccess.open(FILE, FileAccess.WRITE).store_string("{\"version\": 1}")
	t.ok("not a replay" in Replay.load_file(FILE, k.rules).error, "a partial file is refused")
	DirAccess.remove_absolute(FILE)


func _start_states(t: Check) -> void:
	# A state in the middle of a match has presses remembered, and still loads.
	var middle: Dictionary = Match.new_state(k.rules)
	Match.advance(middle, k.rules, [Kit.R, Kit.L])
	t.equal(Replay.save(FILE, k.rules, middle, []), "", "saves a later start")
	t.equal(Replay.load_file(FILE, k.rules).error, "", "and loads it")
	var damage: Array[Callable] = [
		func(s: Dictionary) -> void: s.clear(),
		func(s: Dictionary) -> void: s.erase("view"),
		func(s: Dictionary) -> void: s.extra = 1,
		func(s: Dictionary) -> void: s.fighters.pop_back(),
		func(s: Dictionary) -> void: s.fighters[1].erase("x"),
		func(s: Dictionary) -> void: s.fighters[0].x = "0",
		func(s: Dictionary) -> void: s.fighters[0].buffers.pop_back(),
		func(s: Dictionary) -> void: s.fighters[0].presses = [{"at": 1}],
		func(s: Dictionary) -> void: s.projectiles = [1],
	]
	for i: int in damage.size():
		var broken: Dictionary = middle.duplicate(true)
		damage[i].call(broken)
		t.equal(Replay.save(FILE, k.rules, broken, []), "", "damaged start %d is saved" % i)
		t.ok("damaged" in Replay.load_file(FILE, k.rules).error, "damaged start %d is refused" % i)
	DirAccess.remove_absolute(FILE)


func _hashable(t: Check) -> void:
	for value: Variant in [{"a": true}, {"a": 1.0}, [null], {1: 2}, [[{"a": [2.5]}]]]:
		t.equal(StateHash.of(value), StateHash.UNHASHABLE, "%s has no hash" % [value])
	t.ok("cannot be hashed" in Replay.save(FILE, {"a": 1.0}, {}, []), "nor a replay")
	# Two unhashable things must not pass for equal.
	FileAccess.open(FILE, FileAccess.WRITE).store_string(
			"{\"version\": 1, \"data_hash\": -1, \"start\": {}, \"inputs\": []}")
	t.ok("cannot be hashed" in Replay.load_file(FILE, {"a": 1.0}).error, "nor one loaded")
	DirAccess.remove_absolute(FILE)
	t.ok(_hashes.min() >= 0, "every state of the clean match had a hash")
