# Throws and Deflect with real inputs: what beats what, the time to break a
# throw, the Deflect's window and cost, and the one answer to its follow-up.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Fx := preload("res://sim/fx.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const T: int = InputWord.THROW
const J: int = InputWord.JUMP
## Guard with toward, which from neutral is a Deflect, as each player holds it.
const D1: int = InputWord.GUARD | InputWord.RIGHT
const D2: int = InputWord.GUARD | InputWord.LEFT
const G: int = InputWord.GUARD
const AWAY1: int = InputWord.LEFT

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_throw(t)
	_escape(t)
	_what_it_misses(t)
	_what_beats_what(t)
	_deflect(t)
	_window(t)
	_answer(t)
	_in_the_air(t)


func _events(kind: String, who: int = -1) -> Array:
	return k.events.filter(func(e: Dictionary) -> bool:
		return e.kind == kind and (who < 0 or e.who == who))


# Both standing this far apart, and ticks played until the word has done its work.
func _start(apart: int = 10000) -> void:
	k.reset()
	s.apart(apart)


func _gap() -> int:
	return Fx.isqrt((int(k.fighter(1).x) - int(k.fighter(0).x)) ** 2
			+ (int(k.fighter(1).z) - int(k.fighter(0).z)) ** 2)


func _throw(t: Check) -> void:
	for guard: int in [0, G, G | InputWord.DOWN]:
		_start()
		k.hold(T, guard)
		k.hold(0, guard, 15)
		t.equal(_events("grab").size(), 0, "no grab before tick 17")
		k.hold(0, guard)
		t.equal([_events("grab").size(), k.fighter(1).action], [1, "held"],
				"grabbed on tick 17, guarding or not (%d)" % guard)
		k.hold(0, guard, 11)
		t.equal(k.fighter(1).health, 1000, "nothing yet while it can still be broken")
		k.hold(0, guard)
		t.equal([k.fighter(1).health, k.fighter(1).action, k.fighter(0).action], [900, "fall", "toss"],
				"thrown 12 ticks after the grab")
		t.ok(int(k.fighter(1).x) > int(k.fighter(0).x), "a toward throw keeps the sides")
	_start()
	k.hold(AWAY1 | T)
	k.hold(0, 0, 40)
	t.ok(int(k.fighter(1).x) < int(k.fighter(0).x), "an away throw swaps them")
	# Against the edge there is no room behind: nobody ends outside.
	k.reset()
	var limit: int = int(k.rules.arena.radius) - int(k.rules.movement.body_radius)
	k.place(0, -limit, 0)
	k.place(1, -limit + 9000, 0)
	k.hold(AWAY1 | T)
	k.hold(0, 0, 60)
	for i: int in 2:
		t.ok(absi(k.fighter(i).x) <= limit, "fighter %d stays inside, at %d" % [i, k.fighter(i).x])
	t.ok(int(k.fighter(1).x) < int(k.fighter(0).x), "and the sides still swap")
	_start(14000)
	k.hold(T)
	k.hold(0, 0, 60)
	t.equal([_events("grab").size(), k.fighter(0).action], [0, "idle"], "out of reach it misses")
	_start()
	k.hold(T, InputWord.UP)
	k.hold(0, 0, 30)
	t.equal(_events("grab").size(), 0, "a sidestep gets out of its way")


# Whether a Throw pressed this many ticks from the grab breaks it.
func _broken(offset: int, hold: bool = false) -> bool:
	_start()
	k.hold(T)
	var grab: int = 17
	for tick: int in range(2, grab + 20):
		var pressed: bool = tick == grab + offset or (hold and tick > grab + offset)
		k.hold(0, T if pressed else 0)
	return not _events("escape").is_empty() and k.fighter(1).health == 1000


func _escape(t: Check) -> void:
	for offset: int in range(-9, 16):
		t.equal(_broken(offset), offset >= -6 and offset <= 12,
				"a Throw pressed %d ticks from the grab" % offset)
	_start()
	k.hold(T, G)
	# Held since before the grab counted as nothing.
	k.hold(0, T, 40)
	t.equal([_events("grab").size(), _events("escape").size()], [1, 0],
			"a Throw pressed too early and held does not break the grab")
	t.ok(not _broken(-12, true), "a button only held does not break it")
	_start()
	k.hold(T)
	k.hold(0, 0, 18)
	k.hold(0, T)
	k.hold(0, 0, 20)
	t.equal([_gap(), k.fighter(0).action, k.fighter(1).action], [15000, "idle", "idle"],
			"broken, they end 150 cm apart and level")
	_start()
	k.hold(T, T)
	k.hold(0, 0, 45)
	t.equal([_events("escape").size(), _gap(), k.fighter(0).health, k.fighter(1).health],
			[1, 15000, 1000, 1000], "two throws break each other")


func _what_it_misses(t: Check) -> void:
	# A jumper, who is off the ground.
	_start()
	k.hold(T, J)
	k.hold(0, 0, 25)
	t.equal(_events("grab").size(), 0, "a throw misses the air")
	# Block stun and an ordinary hit's stagger.
	for guard: int in [G, 0]:
		var began: int = s.begin("Heel", 10000, guard)
		s.contact(began, guard)
		var seen: Array = []
		k.hold(T, guard)
		for i: int in 40:
			if k.fighter(1).action in ["blockstun", "stagger"]:
				seen.append(_events("grab").size())
			k.hold(0, guard)
		t.ok(not seen.is_empty() and seen.max() == 0, "no throw joins a hit or a block (%d)" % guard)
	# Getting up, and 8 ticks more.
	_start()
	k.hold(T)
	k.hold(0, 0, 29)
	while k.fighter(1).action != "rise":
		k.hold(0, 0)
	while k.fighter(1).action == "rise":
		k.hold(0, 0)
	s.apart(9000)
	t.equal(k.fighter(1).throw_safe, 8, "safe from throws for 8 ticks once up")


func _what_beats_what(t: Check) -> void:
	# A strike landing as the throw would grab wins, and so does an earlier one.
	_start()
	k.hold(T)
	k.hold(0, InputWord.KICK)
	k.hold(0, 0, 30)
	t.equal([_events("grab").size(), _events("hit", 1).size()], [0, 1], "a strike beats a throw")
	t.ok(not _events("counter", 1).is_empty(), "and catching its start is a counter")
	_start()
	k.hold(T)
	k.hold(0, 0, 4)
	k.hold(0, InputWord.KICK, 1)
	k.hold(0, 0, 11)
	t.equal(_events("grab").size(), 0, "on the same tick too")
	_start()
	k.hold(T, D2)
	k.hold(0, D2, 20)
	t.equal(_events("grab").size(), 1, "a throw beats a Deflect")


func _deflect(t: Check) -> void:
	_start(15000)
	k.hold(V)
	k.hold(0, 0, 9)
	k.hold(0, D2)
	t.equal(k.fighter(1).action, "deflect", "Guard with toward is a Deflect")
	while _events("deflected").is_empty():
		k.hold(0)
	t.equal([_events("deflected", 1).size(), k.fighter(0).action, k.fighter(1).action, k.fighter(1).health],
			[1, "stagger", "idle", 1000], "the strike is caught and the defender is free")
	t.equal(k.state.freeze, 9, "both freeze a moment")
	var staggered: int = 0
	while k.fighter(0).action == "stagger":
		var frozen: int = k.state.freeze
		k.hold(0)
		staggered += int(frozen == 0)
	t.equal(staggered - 1, 26, "the attacker staggers 26 ticks")
	# The stagger is one a throw does reach.
	_start(12000)
	k.hold(H)
	k.hold(0, 0, 6)
	k.hold(0, D2)
	k.hold(0, 0, 16)
	k.hold(0, T)
	k.hold(0, 0, 40)
	t.equal(_events("grab", 1).size(), 1, "a deflected attacker can be thrown")


# Active from its tick 2 to its tick 13, then 18 ticks of rest.
func _window(t: Check) -> void:
	for early: int in range(1, 19):
		var began: int = s.begin("Straight Cut", 15000)
		k.hold(0, 0, 16 - early)
		k.hold(0, D2)
		s.contact(began)
		var tick: int = early
		t.equal(_events("deflected").size(), int(tick >= 2 and tick <= 13),
				"a Deflect on its tick %d" % tick)
	_start(60000)
	k.hold(0, D2)
	var held: int = 1
	while k.fighter(1).action == "deflect":
		k.hold(0)
		held += 1
	t.equal(held - 1, 31, "one that catches nothing is 31 ticks")
	t.equal(_events("deflect_failed", 1).size(), 1, "and says so once")


# Player 1 attacks and is deflected; player 2 follows up with a Straight Cut and
# player 1 answers this many ticks into the stagger.
func _answered(wait: int, again: bool = false) -> void:
	_start(15000)
	k.hold(H)
	k.hold(0, 0, 6)
	k.hold(0, D2)
	while _events("deflected").is_empty():
		k.hold(0)
	k.hold(0, 0, 9)
	k.hold(0, V)
	k.hold(0, 0, wait)
	k.hold(D1)
	if again:
		k.hold(0)
		k.hold(D1)


func _answer(t: Check) -> void:
	# The cut lands on its tick 17.
	for wait: int in range(5, 18):
		_answered(wait)
		k.hold(0, 0, 40)
		var into: int = 17 - (wait + 2) + 1
		t.equal(_events("deflected", 0).size(), int(into >= 1 and into <= 7),
				"an answer %d ticks before the hit" % (into - 1))
	_answered(12)
	k.hold(0, 0, 20)
	t.equal([k.fighter(1).action, k.fighter(0).action], ["stagger", "idle"],
			"an answer that works turns it round")
	# One that catches nothing costs: free at the later of the two.
	for wait: int in [0, 14]:
		_start(60000)
		k.hold(H)
		k.fighter(0).action = "stagger"
		k.fighter(0).attack = ""
		k.fighter(0).action_tick = 0
		k.fighter(0).stun = 26
		k.fighter(0).parried = 1
		k.fighter(0).answer = 1
		k.hold(0, 0, wait)
		k.hold(D1)
		var more: int = 0
		while k.fighter(0).action == "stagger":
			k.hold(0)
			more += 1
		t.equal(more + wait + 1, maxi(26, wait + 25) + 1, "a failed answer on tick %d" % (wait + 1))
	# Only once, and only against the direct follow-up.
	_answered(0, true)
	k.hold(0, 0, 30)
	t.equal(_events("deflected", 0).size(), 0, "there is one answer and no second")


# Deflected in the air, the attacker falls straight down and serves it there.
func _in_the_air(t: Check) -> void:
	_start(15000)
	k.hold(J)
	k.hold(0, 0, 10)
	k.hold(H)
	k.hold(0, D2, 1)
	for i: int in 12:
		if not _events("deflected").is_empty():
			break
		k.hold(0)
	t.equal(_events("deflected", 1).size(), 1, "an air attack can be deflected")
	var x: int = k.fighter(0).x
	var launched: bool = false
	k.hold(0, 0, 9)
	while int(k.fighter(0).y) > 0:
		k.hold(0)
		launched = launched or k.fighter(0).action != "stagger"
	t.equal([launched, k.fighter(0).x, k.fighter(0).action], [false, x, "stagger"],
			"it drops where it was and staggers on the ground")
