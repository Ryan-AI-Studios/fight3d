# Reports how long one tick and an 8 tick rewind take on this machine.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Match := preload("res://sim/match.gd")
const Session := preload("res://session/session.gd")


func run(t: Check) -> void:
	var k := Kit.new()
	k.seed_with(8)
	var words: Array = []
	for tick: int in 5000:
		words.append([k.random_word(0), k.random_word(1)])
	var started: int = Time.get_ticks_usec()
	for pair: Array in words:
		Match.advance(k.state, k.rules, pair)
	var tick_usec: float = float(Time.get_ticks_usec() - started) / words.size()

	var rewinds: int = 300
	var spent: int = 0
	var full: int = 0
	var session := Session.new(k.rules)
	for round_number: int in rewinds:
		var at: int = session.state.tick
		for i: int in 8:
			session.advance([words[at + i][0], Session.UNKNOWN])
		# A guess that is certainly wrong for the oldest tick replays all 8.
		var guess: int = session._frames[0].words[1]
		started = Time.get_ticks_usec()
		var replayed: int = session.correct(at, 1, guess ^ Kit.U)
		spent += Time.get_ticks_usec() - started
		full += int(replayed == 8)
		for i: int in range(1, 8):
			session.correct(at + i, 1, words[at + i][1])
	print("Average tick: %.1f us. Average 8 tick rewind: %.1f us." % [tick_usec,
			float(spent) / rewinds])
	t.equal(full, rewinds, "every timed rewind replayed 8 ticks")
