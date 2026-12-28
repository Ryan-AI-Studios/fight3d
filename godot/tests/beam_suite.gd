# Horizon: how it aims and reaches, what a guard or a Deflect does to it, and
# what happens between two.
extends RefCounted

const Check := preload("res://tests/check.gd")
const EnergyKit := preload("res://tests/energy_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")

var s := EnergyKit.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_fires(t)
	_reach(t)
	_guards(t)
	_line(t)
	_sidestep(t)
	_clash(t)
	_shots(t)
	_ends_a_round(t)


func _fires(t: Check) -> void:
	for player: int in 2:
		s.start(40000)
		var other: Dictionary = k.fighter(1 - player)
		s.press("Horizon", player)
		k.hold(0, 0, 36)
		t.equal(s.events("hit").size(), 0, "nothing before tick 38")
		k.hold(0)
		t.equal([s.events("beam").size(), s.events("hit").size(), s.events("swing").size()], [1, 1, 0],
				"it fires and hits on tick 38")
		k.hold(0, 0, 60)
		t.equal([s.events("hit").size(), 1000 - int(other.health), s.events("knockdown").size()],
				[1, 180, 1], "once, for 180, and down (player %d)" % (player + 1))


func _reach(t: Check) -> void:
	for case: Array in [[118000, 1], [119000, 0]]:
		s.start(case[0])
		s.press("Horizon")
		k.hold(0, 0, 60)
		t.equal(s.events("hit").size(), case[1], "its far end, at %d" % case[0])


func _guards(t: Check) -> void:
	s.start(40000)
	s.press("Horizon", 0, Kit.G)
	k.hold(0, Kit.G, 60)
	t.equal([s.events("block").size(), 1000 - int(k.fighter(1).health)], [1, 18],
			"a guard takes a tenth")
	# A Deflect live as it fires does nothing to it.
	s.start(40000)
	s.press("Horizon")
	k.hold(0, 0, 31)
	k.hold(0, Kit.G | Kit.L)
	k.hold(0, 0, 3)
	var at: int = k.fighter(1).action_tick
	t.ok(k.fighter(1).action == "deflect" and at >= 2 and at <= 13, "a Deflect is live")
	k.hold(0, 0, 2)
	t.equal([s.events("hit").size(), s.events("deflected").size()], [1, 0], "and the beam goes through")


# The aim follows for a while and then holds.
func _line(t: Check) -> void:
	s.start(40000)
	s.press("Horizon")
	var turned: int = 0
	var last_turn: int = 0
	while int(k.fighter(0).attack_tick) < 50:
		var facing: int = k.fighter(0).facing
		# Carried sideways the whole time.
		k.place(1, k.fighter(1).x, int(k.fighter(1).z) + 700)
		k.hold(0)
		if int(k.fighter(0).facing) != facing:
			turned += 1
			last_turn = k.fighter(0).attack_tick
	t.ok(turned > 10, "it follows while it charges")
	t.equal(last_turn, 38 - 12, "and holds its line from tick 26")


# Whether player 2, sidestepping from the given tick of the beam on, is hit.
func _hit_stepping(distance: int, side: int, from: int) -> bool:
	s.start(distance)
	s.press("Horizon")
	while int(k.fighter(0).attack_tick) < 60 and k.fighter(0).attack != "":
		k.hold(0, side if int(k.fighter(0).attack_tick) >= from - 1 else 0)
	return not s.events("hit").is_empty()


func _sidestep(t: Check) -> void:
	var locked: int = 38 - int(k.rules.combat.beam_lock_ticks)
	for distance: int in [15000, 40000, 100000]:
		for side: int in [Kit.U, Kit.D]:
			var safe: Array = []
			for from: int in range(locked + 1, 39):
				if not _hit_stepping(distance, side, from):
					safe.append(from)
			t.ok(not safe.is_empty() and safe[0] == locked + 1
					and safe.size() == int(safe.back()) - locked,
					"every step from the lock to the last safe one escapes, %s" % [safe])
			var last: int = safe.back() if not safe.is_empty() else 0
			print("Beam: last safe sidestep tick %d of 38 at %d apart" % [last, distance])
			t.ok(last < 38 and _hit_stepping(distance, side, 38),
					"a step on the firing tick does not escape")


func _clash(t: Check) -> void:
	s.start(60000)
	k.hold(s.word("Horizon", 0), s.word("Horizon", 1))
	k.hold(0, 0, 70)
	var met: Array = s.events("beam_clash")
	t.equal(met.map(func(e: Dictionary) -> Array: return [e.x, e.z]), [[0, 0]], "they meet midway")
	t.equal([s.events("beam").size(), s.events("beam_clash").size(), s.events("hit").size(),
			k.fighter(0).health, k.fighter(1).health], [2, 1, 0, 1000, 1000],
			"opposing beams both go out")


func _shots(t: Check) -> void:
	for player: int in 2:
		s.start(150000)
		s.press("Loose Wind", player)
		k.hold(0, 0, 9)
		s.press("Horizon", 1 - player)
		k.hold(0, 0, 36)
		t.equal([s.events("projectile").size(), k.state.projectiles.size(),
				s.events("beam").size()], [1, 1, 0], "still flying as the beam is about to fire")
		k.hold(0)
		var gone: Array = s.events("projectile_gone")
		t.equal([s.events("beam").size(), k.state.projectiles.size(), gone.size()], [1, 0, 1],
				"a beam destroys a projectile")
		t.equal(gone.map(func(e: Dictionary) -> int: return e.tick),
				s.events("beam").map(func(e: Dictionary) -> int: return e.tick), "on the tick it fires")
		# Its own beam passes what it threw.
		s.start(150000)
		s.press("Loose Wind", player)
		k.hold(0, 0, 58)
		s.press("Horizon", player)
		k.hold(0, 0, 37)
		t.equal([s.events("beam").size(), k.state.projectiles.size()], [1, 1],
				"its own shot flies on (%d)" % player)


func _ends_a_round(t: Check) -> void:
	for player: int in 2:
		s.start(40000)
		k.fighter(1 - player).health = 100
		s.press("Horizon", player)
		k.hold(0, 0, 37)
		t.equal([k.fighter(1 - player).health, k.state.phase, k.state.winner], [0, "closing", player],
				"a round ends by the beam")
