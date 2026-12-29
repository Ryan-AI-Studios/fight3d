# Stone Rhythm's press round the freeze, what the stances tell sounds and
# effects, and the mark of a knock off the staff.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Perch := preload("res://sim/perch.gd")
const Stance := preload("res://tests/stance_kit.gd")
const Match := preload("res://sim/match.gd")
const StateHash := preload("res://session/state_hash.gd")
const InputWord := preload("res://sim/input_word.gd")


func run(t: Check) -> void:
	_held(t)
	_rewind(t)
	_events(t)
	_knocked(t)


# Pokes and waits for the freeze. Returns the kit.
func _poked(long: bool) -> Stance:
	var s := Stance.new()
	s.apart(20000)
	var poke: int = s.toward() | Stance.V
	s.hold(poke)
	while int(s.me().hit) == 0:
		s.hold(poke if long else 0)
	return s


func _held(t: Check) -> void:
	var s: Stance = _poked(true)
	t.equal(s.me().long, 1, "the held poke is long")
	var seen: bool = false
	for i: int in 30:
		s.hold(s.toward() | Stance.V)
		seen = seen or s.me().attack == "Stone Rhythm"
	t.ok(not seen, "a button held since the poke is no press")


func _rewind(t: Check) -> void:
	var s: Stance = _poked(false)
	s.hold(0, 0, int(s.k.state.freeze) - 2)
	s.hold(Stance.V)
	t.ok(int(s.k.state.freeze) > 0, "pressed with time still standing")
	var saved: Dictionary = s.k.state.duplicate(true)
	var trail: Array[int] = []
	for i: int in 12:
		s.hold(0)
		trail.append(StateHash.of(s.k.state))
	t.equal(s.me().attack, "Stone Rhythm", "it counts")
	s.k.state = saved
	for i: int in 12:
		s.hold(0)
		t.equal(StateHash.of(s.k.state), trail[i], "replayed from the freeze, tick %d" % i)


# The kinds of every event while words are held.
func _told(s: Stance, words: Array, other: Array = []) -> Array[String]:
	var told: Array[String] = []
	for i: int in words.size():
		var theirs: int = other[i] if i < other.size() else 0
		for event: Dictionary in Match.advance(s.k.state, s.k.rules, [words[i], theirs]):
			told.append(event.kind)
	return told


func _spread(word: int, count: int) -> Array:
	var words: Array = []
	words.resize(count)
	words.fill(word)
	return words


func _events(t: Check) -> void:
	var s := Stance.new()
	s.apart(40000)
	var told: Array[String] = _told(s, [s.away() | Stance.K] + _spread(0, 30)
			+ [InputWord.GUARD] + _spread(0, 30))
	t.equal([told.count("perch"), told.count("hop_off")], [1, 1], "the climb and the hop, once each")
	s = Stance.new()
	s.apart(20000)
	told = _told(s, [Stance.Kit.D, s.toward() | Stance.K] + _spread(0, 40))
	t.equal(told.count("false_step"), 1, "the roll, once")
	s = Stance.new()
	s.apart(60000)
	told = _told(s, _spread(Stance.H, 14) + _spread(0, 60))
	t.equal(told.count("staff_grow"), 1, "the staff running out, once")
	# A move from the top that ends there is no new climb.
	s = Stance.new()
	s.apart(40000)
	told = _told(s, [s.away() | Stance.K] + _spread(0, 20) + [Stance.H] + _spread(0, 60))
	t.equal(told.count("perch"), 1, "settling back is not climbing")
	t.ok(told.count("swing") == 1 and s.me().action == Perch.ACTION and s.me().attack == "",
			"he struck from up there and sat down again: %s" % s.me().action)


func _knocked(t: Check) -> void:
	var s := Stance.new()
	s.apart(18000)
	s.hold(s.away() | Stance.K)
	s.hold(0, 0, 20)
	var told: Array[String] = _told(s, _spread(0, 40), [Stance.V] + _spread(0, 39))
	t.equal(told.count("knocked_off"), 1, "told once")
	t.ok(s.me().action == "fall" and int(s.me().off_perch) > 20, "and marked while he falls")
	s.run_out(200)
	s.apart(18000)
	s.attack("Root Splitter")
	told = _told(s, _spread(0, 40))
	t.equal([s.me().action, s.me().off_perch, told.count("knocked_off")], ["fall", 0, 0],
			"a knockdown from the floor is not")
