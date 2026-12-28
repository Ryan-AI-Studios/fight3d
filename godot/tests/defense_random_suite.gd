# Random matches made of throws, Deflects and strikes at close range, with
# little health so that rounds end. Swapped, mirrored and replayed late, they
# must still agree, and every outcome must have happened.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Match := preload("res://sim/match.gd")
const Session := preload("res://session/session.gd")
const StateHash := preload("res://session/state_hash.gd")
const InputWord := preload("res://sim/input_word.gd")

const TICKS: int = 6000
const WANTED: Array[String] = ["grab", "escape", "deflected", "deflect_failed", "round_end",
		"round_start"]

var k := Kit.new()


func run(t: Check) -> void:
	var words: Array = []
	var other := Kit.new()
	var mirror := Kit.new()
	k.reset()
	other.reset()
	mirror.reset()
	other.state.fighters.reverse()
	k.seed_with(5)
	var held: Array = [0, 0]
	var swapped_at: int = -1
	var mirrored_at: int = -1
	var mirrored_words: Array = []
	for tick: int in TICKS:
		for player: int in 2:
			if k.next(5) == 0:
				held[player] = _word(player)
		words.append(held.duplicate())
		k.hold(held[0], held[1])
		other.hold(held[1], held[0])
		if swapped_at < 0 and (other.fighter(0) != k.fighter(1) or other.fighter(1) != k.fighter(0)):
			swapped_at = tick
	var counts: Dictionary = {}
	for event: Dictionary in k.events:
		counts[event.kind] = int(counts.get(event.kind, 0)) + 1
	# The same inputs, left and right exchanged, from one side for both.
	k.reset()
	for tick: int in TICKS:
		var word: int = words[tick][0]
		mirror.hold(word, _turned(word))
		var a: Dictionary = mirror.fighter(0)
		var b: Dictionary = mirror.fighter(1)
		if mirrored_at < 0 and not (b.x == -a.x and b.z == a.z and b.action == a.action
				and b.health == a.health and b.throw_press == a.throw_press
				and b.counter_tick == a.counter_tick):
			mirrored_at = tick
		mirrored_words.append(word)
	t.equal([swapped_at, mirrored_at], [-1, -1], "first tick where swapped or mirrored play differed")
	for kind: String in WANTED:
		t.ok(int(counts.get(kind, 0)) > 0, "the random match had a " + kind)
	print("Defense match: %s" % [WANTED.map(
			func(kind: String) -> String: return "%s %d" % [kind, int(counts.get(kind, 0))])])
	_late(t, words)


func _word(player: int) -> int:
	var toward: int = InputWord.RIGHT if int(k.fighter(player).side) > 0 else InputWord.LEFT
	var choices: Array[int] = [0, 0, toward, toward, toward, InputWord.THROW, InputWord.THROW,
			InputWord.GUARD | toward, InputWord.GUARD | toward, InputWord.HORIZONTAL,
			InputWord.VERTICAL, InputWord.KICK, InputWord.JUMP, InputWord.GUARD]
	return choices[k.next(choices.size())]


static func _turned(word: int) -> int:
	var result: int = word & ~(InputWord.LEFT | InputWord.RIGHT)
	if word & InputWord.LEFT != 0:
		result |= InputWord.RIGHT
	if word & InputWord.RIGHT != 0:
		result |= InputWord.LEFT
	return result


# Player 2's inputs arrive 5 ticks late, so that rewinds cross every outcome.
func _late(t: Check, words: Array) -> void:
	var straight: Dictionary = Match.new_state(k.rules)
	for pair: Array in words:
		Match.advance(straight, k.rules, pair)
	var session := Session.new(k.rules)
	var replayed: int = 0
	for tick: int in TICKS:
		session.advance([words[tick][0], Session.UNKNOWN])
		if tick >= 5:
			replayed += maxi(session.correct(tick - 5, 1, words[tick - 5][1]), 0)
	for tick: int in range(TICKS - 5, TICKS):
		session.correct(tick, 1, words[tick][1])
	t.equal(StateHash.of(session.state), StateHash.of(straight), "late inputs end the same way")
	t.ok(replayed > TICKS, "after %d ticks replayed" % replayed)
