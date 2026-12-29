# Stone Echo: what is cast, what the copy repeats and what ends it, from both
# sides.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Echoes := preload("res://tests/echo_kit.gd")
const InputWord := preload("res://sim/input_word.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const E: int = InputWord.ENERGY
const NEAR: int = Echoes.NEAR

var s: Echoes


func run(t: Check) -> void:
	for place: int in 2:
		s = Echoes.new("itsuki", place)
		_cast(t)
		_lasts(t)
		_repeats(t)
		_answered(t)
		_crumbles(t)


func _cast(t: Check) -> void:
	var segment: int = s.k.rules.combat.energy_segment
	s.apart(NEAR)
	s.me().energy = s.full()
	var x: int = s.me().x
	s.cast_now()
	t.equal([s.me().action, s.me().attack, s.me().energy], ["stone_echo", "", s.full() - segment],
			"away E casts, attacks nothing and pays one bar")
	s.run_out(18)
	t.equal(s.me().echo, 0, "no copy before tick 20")
	s.run_out(1)
	t.equal([s.me().echo, s.me().echo_x], [1, x], "it appears where he stands on tick 20")
	s.run_out(20)
	t.equal(s.me().action, "stone_echo", "he recovers until tick 40")
	s.run_out(1)
	t.equal(s.me().action, "idle", "and is free on tick 41")
	var energy: int = s.me().energy
	s.cast_now()
	t.equal([s.me().action != "stone_echo", s.me().energy], [true, energy],
			"one copy at a time, at no cost")
	s.apart(NEAR)
	s.me().energy = segment - 1
	s.cast_now()
	t.equal([s.me().action != "stone_echo", s.me().energy], [true, segment - 1], "no bar, no copy")
	t.equal(s.events("no_energy").size(), 1, "and it says so")


func _lasts(t: Check) -> void:
	s.stand()
	var age: int = s.me().echo
	s.run_out(90 - age)
	t.equal(s.me().echo, 90, "it stands 90 ticks")
	s.run_out(1)
	t.equal([s.me().echo, s.events("echo_gone").size()], [0, 1], "then crumbles")


func _repeats(t: Check) -> void:
	s.stand()
	var full: int = s.foe().health
	var energy: Array = [s.me().energy, s.foe().energy]
	s.hold(H)
	t.equal(s.me().echo_move, "Lazy Swing", "the strike is taken up")
	var start: int = s.moves()["Lazy Swing"].start
	s.run_out(20 + start - 2)
	t.equal(s.foe().health, full, "not before its time")
	s.run_out(1)
	t.equal(full - int(s.foe().health), 22, "20 ticks after his own would, for half, rounded down")
	t.equal(s.foe().action, "stagger", "with the hit's own result")
	t.equal([s.me().energy, s.foe().energy], energy, "no bar moves")
	var hit: Dictionary = s.events("hit")[0]
	t.ok(hit.get("echo", false) and hit.move == "Lazy Swing", "the event says it is the copy's")
	s.run_out(int(s.k.rules.combat.freeze_light) + int(s.moves()["Lazy Swing"].live))
	t.equal(s.me().echo, 0, "and it is gone once its live ticks are over")

	# By the sticks alone, from where he steps to.
	s.apart(NEAR)
	s.me().energy = s.full()
	s.cast_now()
	s.run_out(40)
	s.hold(s.away(), 0, 60)
	t.ok(absi(int(s.me().x) - int(s.foe().x)) > 30000, "he has walked off")
	s.run_out(5)
	full = s.foe().health
	t.ok(int(s.me().echo) != 0, "the copy still stands")
	s.hold(V)
	s.run_out(60)
	t.equal(full - int(s.foe().health), 37, "Pole Drop by the copy alone")


func _answered(t: Check) -> void:
	s.stand()
	var full: int = s.foe().health
	var energy: int = s.foe().energy
	s.hold(H, InputWord.GUARD)
	s.hold(0, InputWord.GUARD, 45)
	t.equal([s.foe().health, s.foe().energy, s.events("block").size()], [full, energy, 1],
			"it is blocked as the strike is")

	s.stand()
	s.hold(InputWord.DOWN | V, InputWord.GUARD)
	s.hold(0, InputWord.GUARD, 50)
	t.equal(full - int(s.foe().health), 25, "a low one passes a standing guard")

	s.stand()
	s.hold(H)
	var start: int = s.moves()["Lazy Swing"].start
	s.run_out(20 + start - 7)
	s.hold(0, InputWord.GUARD)
	# His away is the dummy's toward.
	s.hold(0, InputWord.GUARD | s.away())
	s.run_out(8)
	t.equal([s.foe().health, s.me().echo], [full, 0], "a Deflect stops it and shatters the copy")
	t.ok(s.events("echo_gone").size() == 1 and int(s.events("echo_gone")[0].strength) == 1,
			"shattered, not crumbled")
	t.ok(s.me().action != "stagger", "and he does not stagger")

	s.stand()
	s.hold(V)
	s.run_out(19)
	s.k.place(1 - s.who, int(s.me().echo_x), 15000)
	s.run_out(40)
	t.ok(int(s.foe().health) < full, "it turns to the opponent as it starts")


func _crumbles(t: Check) -> void:
	for name: String in ["First Wind", "Throw"]:
		s.apart(8000 if name == "Throw" else NEAR)
		s.me().energy = s.full()
		s.cast_now()
		s.run_out(40)
		# Back to where he cast, within the dummy's reach.
		s.k.place(s.who, s.me().echo_x, s.me().echo_z)
		if name == "Throw":
			s.hold(0, InputWord.THROW)
		else:
			s.hold(0, H)
		s.run_out(40)
		t.equal([s.me().echo, s.events("echo_gone").size()], [0, 1],
				"hit or grabbed by %s, the copy crumbles" % name)

	s.apart(NEAR)
	s.me().energy = s.full()
	s.cast_now()
	s.run_out(40)
	s.k.place(s.who, s.me().echo_x, s.me().echo_z)
	s.hold(InputWord.GUARD, H)
	s.hold(InputWord.GUARD, 0, 30)
	t.ok(s.events("block").size() == 1 and int(s.me().echo) != 0, "a blocked blow does not")

	# Hit while casting: the bar is spent and no copy comes.
	s.apart(NEAR)
	s.me().energy = s.full()
	var hits: int = s.events("hit").size()
	s.hold(s.away() | E, H)
	t.equal(s.me().action, "stone_echo", "the cast began")
	s.run_out(60)
	t.equal([s.events("hit").size() - hits,
			s.full() - int(s.me().energy) > int(s.k.rules.combat.energy_segment) / 2],
			[1, true], "he was hit, and the bar is spent")
	t.equal([s.me().echo, s.events("echo").size()], [0, 0], "no copy when the cast is broken")
