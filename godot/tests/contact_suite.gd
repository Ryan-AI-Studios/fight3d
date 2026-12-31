# Guard, freeze, Counter Hit, clashes, pushes, punishes and sidesteps.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Fx := preload("res://sim/fx.gd")
const Shapes := preload("res://sim/shapes.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_guard(t)
	_freeze(t)
	_later_live_tick(t)
	_pushes(t)
	_counter(t)
	_clash(t)
	_punish(t)
	_sidestep(t)
	_cover(t)
	_events(t)


func _events_of(kind: String, who: int = 0) -> Array:
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == kind and e.who == who)


func _apart() -> int:
	var a: Dictionary = k.fighter(0)
	var b: Dictionary = k.fighter(1)
	return Fx.isqrt((int(b.x) - int(a.x)) ** 2 + (int(b.z) - int(a.z)) ** 2)


func _guard(t: Check) -> void:
	# Guard pressed on the very tick of contact.
	s.begin("First Wind", 15000)
	k.hold(0, 0, 12)
	k.hold(0, Kit.G)
	t.equal([_events_of("block").size(), k.fighter(1).health], [1, 1000], "guard on the same tick blocks")
	s.begin("First Wind", 15000)
	k.hold(0, 0, 12)
	k.hold(0)
	t.equal([_events_of("hit").size(), k.fighter(1).health], [1, 950], "a late guard does not")
	# A jumper holding Guard cannot block.
	k.reset()
	s.apart(15000)
	k.hold(0, Kit.J)
	k.hold(V, Kit.G, 17)
	k.hold(0, Kit.G, 3)
	t.equal([_events_of("block").size(), _events_of("hit").size()], [0, 1], "no guard in the air")
	t.equal(k.fighter(1).action, "fall", "and hit in the air without a launch, they fall")
	t.equal(_events_of("knockdown").size(), 1, "as a knockdown")
	_guard_switch(t)


# No string of Itsuki's has a low follow-up, so one is made low here. The first
# hit is high, which a crouch goes under, and the second needs the crouch.
func _guard_switch(t: Check) -> void:
	var own := Strike.new()
	var follow: String = own.moves["First Wind"].follow[0]
	own.moves[follow].height = "low"
	var low: int = Kit.G | Kit.D
	for case: Array in [[Kit.G, low, [2, 0], "both hits blocked by ducking in between"],
			[Kit.G, Kit.G, [1, 1], "standing does not block the low one"],
			[low, low, [1, 0], "ducking goes under the first and blocks only the second"]]:
		own.begin("First Wind", 15000, case[0])
		own.k.hold(0, case[0])
		own.k.hold(H, case[0])
		for i: int in 40:
			if own.k.events.any(func(e: Dictionary) -> bool: return e.kind in ["block", "hit"]) \
					or own.k.fighter(0).attack != "First Wind":
				break
			own.k.hold(0, case[0])
		own.k.hold(0, case[1], 40)
		var blocks: int = own.k.events.filter(func(e: Dictionary) -> bool: return e.kind == "block").size()
		var hits: int = own.k.events.filter(func(e: Dictionary) -> bool: return e.kind == "hit").size()
		t.equal([blocks, hits], case[2], case[3])


func _freeze(t: Check) -> void:
	for case: Array in [["First Wind", 0, 6], ["Falling Leaf", 0, 9], ["Heel", Kit.G, 4]]:
		var began: int = s.begin(case[0], 15000, case[1])
		s.contact(began, case[1])
		t.equal(k.state.freeze, case[2], "%s freeze" % case[0])
		var tick: int = k.fighter(0).attack_tick
		var at: int = k.fighter(0).x
		k.hold(0, case[1], int(case[2]))
		t.equal([k.fighter(0).attack_tick, k.fighter(0).x, k.state.freeze], [tick, at, 0],
				"nothing moves during it")
		k.hold(0, case[1])
		t.equal(k.fighter(0).attack_tick, tick + 1, "then it goes on")
	# A press during a freeze is remembered for after it.
	s.begin("First Wind", 15000)
	k.hold(0, 0, 13)
	t.equal(k.state.freeze, 6, "on contact")
	k.hold(H)
	k.hold(0, 0, 30)
	t.equal(_events_of("swing").map(func(e: Dictionary) -> String: return e.move),
			["First Wind", "Second Wind"], "a follow-up pressed during the freeze")


# Contact on the second live tick instead of the first is a tick better.
func _later_live_tick(t: Check) -> void:
	s.begin("First Wind", 60000)
	k.hold(0, 0, 12)
	k.hold(0)
	t.equal(_events_of("hit").size(), 0, "out of reach on the first live tick")
	s.apart(15000)
	k.hold(0)
	t.equal(_events_of("hit").size(), 1, "in reach on the second")
	var free: Array[int] = s.free_ticks(0)
	t.equal(free[1] - free[0], 7, "one tick better than the table")
	k.hold(0, 0, 40)
	t.equal(k.fighter(1).health, 950, "and one attack hits once")


func _pushes(t: Check) -> void:
	for case: Array in [["First Wind", 0, 3000], ["First Wind", Kit.G, 2500], ["Gate Kick", 0, 20000]]:
		var began: int = s.begin(case[0], 12000, case[1])
		s.contact(began, case[1])
		var before: int = k.fighter(1).x
		k.hold(0, case[1], 60)
		t.equal(k.fighter(1).x - before, case[2], "%s pushes %d" % [case[0], case[2]])
	var began: int = s.begin("Passing Cut", 20000)
	s.contact(began)
	var side: int = signi(k.fighter(1).x - k.fighter(0).x)
	k.hold(0, 0, 60)
	t.equal(signi(k.fighter(1).x - k.fighter(0).x), -side, "runs past to the other side")
	t.equal(_apart(), 8000, "and ends 80 cm behind")


func _counter(t: Check) -> void:
	k.reset()
	s.apart(15000)
	# Player 2 starts the slow Root Splitter and is caught in its start.
	k.hold(H, Kit.D | V)
	k.hold(0, 0, 13)
	t.equal(_events_of("counter").size(), 1, "a hit during the start is a Counter Hit")
	t.equal(k.fighter(1).health, 940, "for a fifth more damage")
	t.equal(k.fighter(1).stun, 6 + 2 + 17 + 6, "and 6 more ticks of advantage")
	k.reset()
	s.apart(15000)
	k.hold(H, V)
	k.hold(0, 0, 13)
	t.equal(_events_of("counter").size(), 1, "even from a tick before its own first live tick")
	# Hit while the other's attack is live or resting, it is not a counter.
	k.reset()
	s.apart(60000)
	k.hold(0, Kit.R | H)
	k.hold(0, 0, 29)
	s.apart(15000)
	k.hold(K)
	k.hold(0, 0, 11)
	t.equal([_events_of("counter").size(), k.fighter(1).health], [0, 965], "not after its start")


func _clash(t: Check) -> void:
	k.reset()
	s.apart(15000)
	k.hold(H, H)
	k.hold(0, 0, 13)
	t.equal([k.fighter(0).health, k.fighter(1).health], [950, 950], "two strikes both land")
	t.equal([k.fighter(0).action, k.fighter(1).action], ["stagger", "stagger"], "and both stagger")
	t.equal([_events_of("counter").size(), _events_of("counter", 1).size()], [0, 0],
			"neither as a counter")


# Player 1 blocks' punisher: player 2 blocks Storm Lunge (-12) and answers.
func _punished(start: int) -> Array:
	var strike := Strike.new()
	var heel: Dictionary = strike.k.rules.fighters[1].moves["Heel"]
	heel.total = int(heel.total) + start - int(heel.start)
	heel.start = start
	# This is about Heel: from this near the button would give the knee.
	strike.k.rules.fighters[1].close = {}
	var began: int = strike.begin("Storm Lunge", 9000, Kit.G)
	strike.contact(began, Kit.G)
	var taps: int = 0
	while strike.k.fighter(1).attack == "" and strike.k.state.tick < 200:
		taps += 1
		strike.k.hold(Kit.G, K if taps % 2 == 0 else 0)
	strike.k.hold(Kit.G, 0, 30)
	return strike.k.events.filter(func(e: Dictionary) -> bool:
		return e.who == 1 and e.kind in ["hit", "block"]).map(
			func(e: Dictionary) -> String: return e.kind)


func _punish(t: Check) -> void:
	t.equal(_punished(12), ["hit"], "Start 12 punishes -12")
	t.equal(_punished(13), ["block"], "Start 13 does not")


func _sidestep(t: Check) -> void:
	# A step begun n ticks before the first live tick has moved for n + 1 ticks
	# by then. Tapped, so a dash: it clears a Vertical sooner than the step did.
	for case: Array in [["Straight Cut", 3, 1], ["Straight Cut", 6, 0], ["Straight Cut", 7, 0], ["Straight Cut", 8, 0],
			["First Wind", 7, 1], ["First Wind", 8, 1]]:
		var start: int = s.moves[case[0]].start
		s.begin(case[0], 19000)
		# A step begun this many ticks before the hit.
		k.hold(0, 0, start - 2 - int(case[1]))
		k.hold(0, Kit.U)
		k.hold(0, 0, 20)
		t.equal(_events_of("hit").size(), case[2], "%s against a step %d ticks before" % [case[0], case[1]])


func _events(t: Check) -> void:
	var began: int = s.begin("Rising Moon", 15000)
	s.contact(began)
	k.hold(0, 0, 90)
	for kind: String in ["swing", "hit", "launch"]:
		var found: Array = _events_of(kind)
		t.ok(found.size() == 1 and found[0].move == "Rising Moon" and found[0].strength == 75,
				"a %s event names the move and its strength" % kind)
	t.equal(_events_of("land", 1).size(), 1, "the launched fighter lands")
	t.equal(_events_of("hit")[0].y, 8750, "a hit is placed at the target's middle")
	var ids: Array = k.events.map(func(e: Dictionary) -> int: return e.id)
	var unique: Dictionary = {}
	for id: int in ids:
		unique[id] = true
	t.equal(unique.size(), ids.size(), "every event id is its own")


# The edge of each move's cover, against a body of 35 cm radius.
func _cover(t: Check) -> void:
	var radius: int = k.rules.movement.body_radius
	for name: String in s.moves:
		var move: Dictionary = s.moves[name]
		var out: Array = []
		for offset: int in [-100, 100]:
			var dx: int = 8000
			var dz: int = int(move.cover) + radius + offset
			if move.kind == "horizontal":
				# Off the arc's straight edge, at right angles to it.
				var along: Array[int] = Fx.rotate(8000, 0, move.cover)
				var aside: Array[int] = Fx.rotate(0, radius + offset, move.cover)
				dx = along[0] + aside[0]
				dz = along[1] + aside[1]
			for side: int in [1, -1]:
				out.append(Shapes.touches(move.kind, move.reach, move.cover, 0, dx, dz * side, radius))
		t.equal(out, [true, true, false, false], name + " cover edge, both sides")
