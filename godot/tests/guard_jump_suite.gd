# Guard, duck and jump, tick by tick.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")

var k := Kit.new()


func run(t: Check) -> void:
	_guard(t)
	_jump(t)
	_carried(t)
	_buffer(t)


func _guard(t: Check) -> void:
	k.reset()
	k.hold(Kit.G)
	t.equal(k.fighter(0).action, "guard", "guard from the first tick")
	k.hold(Kit.G | Kit.R, 0, 20)
	t.equal([k.fighter(0).action, k.fighter(0).x], ["guard", -15000], "standing guard stands still")
	k.hold(Kit.G | Kit.D, 0, 30)
	t.equal([k.fighter(0).action, k.fighter(0).z], ["duck", 0], "ducking guard while down is held")
	k.hold(Kit.G)
	t.equal(k.fighter(0).action, "guard", "stands when down is let go")
	k.reset()
	k.hold(Kit.U)
	k.hold(Kit.U | Kit.G, 0, 5)
	k.hold(Kit.G)
	k.hold(Kit.U | Kit.G)
	t.equal([k.fighter(0).action, k.fighter(0).y], ["guard", 0], "guard with up is no jump")


func _jump(t: Check) -> void:
	k.reset()
	k.hold(Kit.G)
	var heights: Array[int] = []
	var actions: Array[String] = []
	for tick: int in 33:
		k.hold(Kit.J if tick == 0 else 0)
		heights.append(k.fighter(0).y)
		actions.append(k.fighter(0).action)
	t.equal(actions.slice(0, 4), ["takeoff", "takeoff", "takeoff", "takeoff"] as Array[String],
			"four ticks of takeoff")
	t.equal(heights.slice(0, 4), [0, 0, 0, 0] as Array[int], "on the ground during takeoff")
	t.equal([heights[4], actions[4]], [1692, "air"], "leaves the ground on tick 5")
	t.equal(actions.count("air"), 24, "in the air for 24 ticks")
	t.equal([heights[15], heights[16], heights.max()], [11000, 11000, 11000], "peaks at 110 cm")
	t.equal([heights[27], actions[27]], [1692, "air"], "last tick in the air")
	t.equal([heights[28], actions[28]], [0, "land"], "lands on tick 29")
	t.equal(actions.count("land"), 4, "four ticks of landing")
	t.equal(actions[32], "idle", "free after landing")
	var kinds: Array = k.events.map(func(e: Dictionary) -> String: return e.kind)
	t.equal(kinds, ["guard", "takeoff", "air", "land"], "events of a jump")


func _carried(t: Check) -> void:
	# [direction at takeoff, final x]
	for case: Array in [[Kit.R, -3000], [Kit.L, -24600], [0, -15000]]:
		k.reset()
		k.hold(Kit.G)
		k.hold(Kit.J | case[0])
		k.hold(case[0], 0, 4)
		k.hold(0, 0, 40)
		t.equal([k.fighter(0).x, k.fighter(0).y], [case[1], 0], "jump carried by %d" % case[0])


func _buffer(t: Check) -> void:
	# Press Jump this many ticks before the first free tick, keeping guard held.
	for early: int in [6, 7]:
		k.reset()
		k.hold(Kit.G)
		k.hold(Kit.J)
		k.hold(Kit.G, 0, 31 - early)
		# The first free tick of the landed fighter is tick 33 of the jump.
		k.hold(Kit.J)
		k.hold(Kit.G, 0, early)
		var expected: String = "takeoff" if early == 6 else "guard"
		t.equal(k.fighter(0).action, expected, "Jump pressed %d ticks early" % early)
