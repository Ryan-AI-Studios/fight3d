# Loose Wind: it flies in the rules, meets guards, sidesteps and Deflects, and
# there is one of each fighter's in the air at a time.
extends RefCounted

const Check := preload("res://tests/check.gd")
const EnergyKit := preload("res://tests/energy_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")

const FAR: int = 40000

var s := EnergyKit.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_flight(t)
	_one_each(t)
	_guards(t)
	_avoided(t)
	_jumped(t)
	_deflected(t)
	_meeting(t)


func _toward(player: int) -> int:
	return Kit.R if player == 0 else Kit.L


func _guard(player: int) -> Array:
	return [0, Kit.G] if player == 0 else [Kit.G, 0]


func _flight(t: Check) -> void:
	for player: int in 2:
		s.start(FAR)
		var other: Dictionary = k.fighter(1 - player)
		s.press("Loose Wind", player)
		k.hold(0, 0, 24)
		t.equal(k.state.projectiles.size(), 0, "nothing flies before tick 26")
		k.hold(0)
		var shot: Dictionary = k.state.projectiles[0]
		var from: int = shot.x
		t.equal([s.events("projectile").size(), s.events("swing").size(), shot.who,
				absi(from - int(k.fighter(player).x))], [1, 0, player, 5000],
				"it appears ahead on tick 26, and no cut is swung")
		k.hold(0)
		t.equal(absi(int(k.state.projectiles[0].x) - from), 1500, "9 meters a second")
		t.equal(s.until("hit"), 19, "it arrives where it has flown to")
		t.equal([1000 - int(other.health), other.action, k.state.projectiles.size(),
				k.fighter(player).shot], [40, "stagger", 0, 0], "40 damage, and it is gone")
	# One that misses leaves the arena.
	s.start(FAR)
	k.place(1, 20000, 30000)
	s.press("Loose Wind")
	k.fighter(0).facing = 0
	k.hold(0, 0, 200)
	t.equal([k.state.projectiles.size(), s.events("projectile_gone").size(), k.fighter(0).shot],
			[0, 1, 0], "out of the arena it is gone")


func _one_each(t: Check) -> void:
	s.start(150000)
	s.press("Loose Wind")
	k.hold(0, 0, 70)
	t.equal(k.fighter(0).attack, "", "recovered, with the first still flying")
	s.press("Loose Wind")
	k.hold(0, 0, 10)
	t.equal([k.fighter(0).attack, k.state.projectiles.size(), s.events("no_energy").size()],
			["", 1, 0], "one at a time, and the press is dropped quietly")
	s.press("Loose Wind", 1)
	k.hold(0, 0, 26)
	t.equal(k.state.projectiles.size(), 2, "the other fighter has its own")


func _guards(t: Check) -> void:
	for player: int in 2:
		for guard: int in [Kit.G, Kit.G | Kit.D]:
			s.start(FAR)
			var held: Array = [0, 0]
			held[1 - player] = guard
			s.press("Loose Wind", player, guard)
			k.hold(held[0], held[1], 60)
			var low: bool = guard != Kit.G
			t.equal([s.events("block").size(), s.events("hit").size(),
					1000 - int(k.fighter(1 - player).health)],
					[0, 1, 40] if low else [1, 0, 4],
					"standing guard stops it for a tenth, ducking guard does not (%d)" % player)


func _avoided(t: Check) -> void:
	for side: int in [Kit.U, Kit.D]:
		s.start(FAR)
		s.press("Loose Wind")
		k.hold(0, 0, 30)
		k.hold(0, side, 40)
		t.equal([s.events("hit").size(), s.events("block").size()], [0, 0],
				"a sidestep leaves its path")


# Every press of Jump from long before the shot arrives to long after.
func _jumped(t: Check) -> void:
	for player: int in 2:
		var cleared: Array[int] = []
		for press: int in 60:
			s.start(FAR, 100, 100)
			s.press("Loose Wind", player)
			k.hold(0, 0, press)
			var words: Array = [0, 0]
			words[1 - player] = Kit.J
			k.hold(words[0], words[1])
			k.hold(0, 0, 80)
			if s.events("hit").is_empty() and s.events("block").is_empty():
				cleared.append(press)
		t.ok(cleared.size() >= 5 and cleared.size() <= 12, "a timed jump clears it (%s)" % [cleared])
		t.ok(not cleared.is_empty() and cleared[-1] - cleared[0] == cleared.size() - 1,
				"in one stretch of presses, too early or too late being hit (%d)" % player)


func _deflected(t: Check) -> void:
	for player: int in 2:
		s.start(FAR, 100, 100)
		var other: int = 1 - player
		s.press("Loose Wind", player)
		k.hold(0, 0, 40)
		var words: Array = [0, 0]
		words[other] = Kit.G | _toward(other)
		k.hold(words[0], words[1])
		k.hold(0, 0, 12)
		t.equal([s.events("shot_deflected").size(), s.events("deflected").size(),
				k.state.projectiles.size(), k.fighter(other).health], [1, 0, 0, 1000],
				"a Deflect makes it disappear (%d)" % player)
		t.equal([k.fighter(other).energy, k.fighter(player).action, k.fighter(player).parried],
				[115, "attack" if int(k.fighter(player).attack_tick) > 0 else "idle", 0],
				"15 Energy, and whoever threw it is not staggered")
		t.equal(k.fighter(other).action, "idle", "and the deflector can act")


func _meeting(t: Check) -> void:
	for distance: int in [FAR, 41500, 100000]:
		s.start(distance)
		k.hold(EnergyKit.E, EnergyKit.E)
		k.hold(0, 0, 90)
		t.equal([s.events("projectile").size(), s.events("projectile_gone").size(),
				s.events("hit").size(), k.state.projectiles.size()], [2, 2, 0, 0],
				"opposing shots vanish, from %d apart" % distance)
