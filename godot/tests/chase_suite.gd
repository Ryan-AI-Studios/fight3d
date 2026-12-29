# After a launch a strike wound up at him steps after him: the combos connect
# from where the launcher does, it stops short of the reach's margin, and nobody
# standing, lying or falling is chased.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Fx := preload("res://sim/fx.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]


func run(t: Check) -> void:
	_easy(t)
	_margin(t)
	_only_launched(t)
	_alike(t)
	_from_the_staff(t)


# The easy combo from each of the four distances, in the open and with the other
# at the arena's edge.
func _easy(t: Check) -> void:
	for name: String in NAMES:
		var s := Strike.new([name, name])
		var easy: Array = s.k.rules.fighters[0].easy_combo
		for distance: int in [9000, 12000, 15000, 18000]:
			var hits: Array = s.route(easy, distance)
			t.ok(hits.size() == easy.size() and s.error == "", "%s from %d: %d of %d %s"
					% [name, distance, hits.size(), easy.size(), s.error])
			s.error = ""
			var at_edge: int = _edge(s.k, easy, distance)
			t.equal(at_edge, easy.size(), "%s at the edge from %d" % [name, distance])


# The same presses with the other near the edge: its hits.
static func _edge(k: Kit, route: Array, distance: int) -> int:
	k.reset()
	var limit: int = int(k.rules.arena.radius) - int(k.rules.movement.body_radius)
	k.place(0, limit - distance - 2000, 0)
	k.place(1, limit - 2000, 0)
	var at: int = 0
	Attacks.begin(k.fighter(0), k.fighter(1), route[0], true)
	for i: int in 300:
		var mine: Dictionary = k.fighter(0)
		var next: int = at + 1
		var word: int = 0
		if next < route.size() and i % 2 == 0:
			var move: Dictionary = k.rules.fighters[0].moves[route[next]]
			word = [1 << 4, 1 << 5, 1 << 6][["H", "V", "K"].find(move.input.split(" ")[-1])]
		k.hold(word)
		if next < route.size() and (mine.queued == route[next]
				or mine.attack == route[next] and int(mine.attack_tick) == 1):
			at = next
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == "hit" and e.who == 0).size()


# Player 1 winds up a move at a launched player 2 this far off, who is held
# still in the air. The distance at the last start tick.
static func _wound(k: Kit, name: String, distance: int, cause: int = Reactions.LAUNCH,
		action: String = Reactions.LAUNCHED, height: int = 8000, hits: int = 1,
		way: int = 0, energy: int = 0) -> int:
	k.reset()
	k.fighter(0).energy = energy
	var half: Array[int] = Fx.rotate(distance >> 1, 0, way)
	k.place(0, -half[0], -half[1])
	k.place(1, half[0], half[1])
	k.fighter(0).facing = way
	var other: Dictionary = k.fighter(1)
	Attacks.begin(k.fighter(0), other, name, true)
	var move: Dictionary = k.rules.fighters[0].moves[name]
	var x: int = other.x
	var z: int = other.z
	for i: int in int(move.start) - 1:
		other.action = action
		other.down_by = cause
		other.y = height
		other.rise = 0
		other.gravity = 0
		other.stun = 100
		other.combo_hits = hits
		other.x = x
		other.z = z
		k.hold(0)
	var dx: int = int(other.x) - int(k.fighter(0).x)
	var dz: int = int(other.z) - int(k.fighter(0).z)
	return Fx.isqrt(dx * dx + dz * dz)


func _margin(t: Check) -> void:
	var k := Kit.new()
	for name: String in ["First Wind", "Falling Leaf", "Heel"]:
		var move: Dictionary = k.rules.fighters[0].moves[name]
		var stop: int = int(move.reach) - int(k.rules.combat.chase_margin)
		var near: int = _wound(k, name, stop + 6000)
		t.ok(absi(near - stop) <= 60, "%s stops %d short of its reach: at %d, wanted %d"
				% [name, int(k.rules.combat.chase_margin), near, stop])
		var far: int = _wound(k, name, 60000)
		var most: int = int(move.travel) + int(move.start) * int(k.rules.combat.chase_speed)
		t.ok(60000 - far <= most and far > stop, "%s from too far off only goes %d" % [name,
				60000 - far])


func _only_launched(t: Check) -> void:
	var k := Kit.new()
	var move: Dictionary = k.rules.fighters[0].moves["First Wind"]
	# Only its own travel, over the ticks watched.
	var alone: int = 40000 - int(move.travel) * (int(move.start) - 1) / int(move.start)
	for case: Array in [["standing", 0, "idle", 0, 0], ["staggered", 0, "stagger", 0, 1],
			["lying", Reactions.STRIKE, Reactions.LIE, 0, 0],
			["knocked down", Reactions.STRIKE, Reactions.FALL, 500, 1],
			["struck as they jumped", Reactions.AIR, Reactions.FALL, 8000, 1],
			["thrown", Reactions.THROW, Reactions.FALL, 0, 0],
			["launched and landed", Reactions.LAUNCH, Reactions.LAUNCHED, 0, 1],
			["out of the combo", Reactions.LAUNCH, Reactions.LAUNCHED, 8000, 5]]:
		var far: int = _wound(k, "First Wind", 40000, case[1], case[2], case[3], case[4])
		t.ok(absi(far - alone) <= 30, "no chase at one %s: %d" % [case[0], 40000 - far])
	# Nor with Energy, a beam or an Ultimate.
	k.rules.combat.chase_speed = 0
	var still: Array[int] = []
	for name: String in ["Drawn Breath", "Loose Wind", "Leaping Arc"]:
		still.append(_wound(k, name, 40000, Reactions.LAUNCH, Reactions.LAUNCHED, 8000, 1, 0, 30000))
	k.rules.combat.chase_speed = 800
	for i: int in 3:
		var name: String = ["Drawn Breath", "Loose Wind", "Leaping Arc"][i]
		t.equal(_wound(k, name, 40000, Reactions.LAUNCH, Reactions.LAUNCHED, 8000, 1, 0, 30000),
				still[i], name + " does not chase, with its Energy")


# Either player, any way round, and again after a rewind.
func _alike(t: Check) -> void:
	var k := Kit.new()
	var told: Array[int] = []
	for way: int in [0, Fx.HALF_TURN, Fx.QUARTER_TURN, Fx.QUARTER_TURN * 3]:
		told.append(_wound(k, "First Wind", 30000, Reactions.LAUNCH, Reactions.LAUNCHED,
				8000, 1, way))
	t.ok(told.max() - told.min() <= 30, "the same any way round: %s" % [told])
	k.reset()
	k.place(0, -7000, 0)
	k.place(1, 7000, 0)
	Attacks.begin(k.fighter(0), k.fighter(1), "Rising Moon", true)
	for i: int in 40:
		k.hold(0)
	Attacks.begin(k.fighter(0), k.fighter(1), "First Wind", true)
	k.hold(0, 0, 5)
	var mid: Dictionary = k.state.duplicate(true)
	k.hold(0, 0, 8)
	var first: Dictionary = k.rules.fighters[0].moves["First Wind"]
	var moved: int = absi(int(k.fighter(0).x) - int(mid.fighters[0].x))
	t.ok(mid.fighters[1].action == Reactions.LAUNCHED and int(mid.fighters[1].y) > 0
			and moved > int(first.travel) * 8 / int(first.start),
			"a chase is going on: moved %d" % moved)
	var after: Array = [k.fighter(0).x, k.fighter(0).z, k.fighter(1).x]
	k.state = mid
	k.hold(0, 0, 8)
	t.equal([k.fighter(0).x, k.fighter(0).z, k.fighter(1).x], after, "restored in mid-chase")
	# Player 2 chases as player 1 does.
	var gaps: Array[int] = []
	for player: int in 2:
		k.reset()
		var side: int = 1 if player == 0 else -1
		k.place(player, -side * 15000, 0)
		k.place(1 - player, side * 15000, 0)
		var other: Dictionary = k.fighter(1 - player)
		Attacks.begin(k.fighter(player), other, "First Wind", true)
		for i: int in 13:
			other.action = Reactions.LAUNCHED
			other.down_by = Reactions.LAUNCH
			other.y = 8000
			other.rise = 0
			other.gravity = 0
			other.combo_hits = 1
			k.hold(0)
		gaps.append(absi(int(k.fighter(1).x) - int(k.fighter(0).x)))
	t.equal(gaps[0], gaps[1], "either player chases alike")


# Dive Kick leaps from the staff and is carried on; the others stay up there.
func _from_the_staff(t: Check) -> void:
	var k := Kit.new(["shihou", "itsuki"])
	for case: Array in [["Dive Kick", true], ["Felled Tree", false], ["Circling Kick", false]]:
		var told: Array[int] = []
		for speed: int in [0, 800]:
			k.reset()
			k.rules.combat.chase_speed = speed
			k.place(0, -20000, 0)
			k.place(1, 20000, 0)
			var other: Dictionary = k.fighter(1)
			Attacks.begin(k.fighter(0), other, case[0], true)
			k.fighter(0).y = 8000
			for i: int in 10:
				other.action = Reactions.LAUNCHED
				other.down_by = Reactions.LAUNCH
				other.y = 8000
				other.rise = 0
				other.gravity = 0
				other.combo_hits = 1
				k.hold(0)
			told.append(int(k.fighter(0).x))
		t.equal(told[1] > told[0] + 4000, case[1], "%s: %s" % [case[0], told])
