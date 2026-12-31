# The ready bounce: how far it goes, when it goes and that it is gone from a
# strike before it can touch.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Bounce := preload("res://view/bounce.gd")


func run(t: Check) -> void:
	_standing(t, true)
	_standing(t, false)
	_strikes(t)
	_states(t)


static func _fighter(action: String, more: Dictionary = {}) -> Dictionary:
	var fighter := {"action": action, "attack": "", "y": 0, "who": 0, "health": 1000}
	fighter.merge(more, true)
	return fighter


static func _laid(bounce: Bounce, fighter: Dictionary, springy: bool, tick: int,
		into: float = 0.0, start: float = 12.0) -> PackedFloat32Array:
	return bounce.lay(fighter, springy, float(tick), into, start)


static func _most(by: PackedFloat32Array) -> float:
	var out: float = 0.0
	for one: float in by:
		out = maxf(out, absf(one))
	return out


# Twenty seconds of standing: how far forward and back, up and down, the heels.
func _standing(t: Check, springy: bool) -> void:
	var who: String = "the springy one" if springy else "the coiled one"
	var bounce := Bounce.new()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var heel: float = 0.0
	var flat: int = 0
	var step: float = 0.0
	var before: PackedFloat32Array = _laid(bounce, _fighter("idle"), springy, 0)
	for tick: int in range(1, 1200):
		var by: PackedFloat32Array = _laid(bounce, _fighter("idle"), springy, tick)
		var at := Vector2(by[Bounce.FORE], by[Bounce.UP])
		low = low.min(at)
		high = high.max(at)
		heel = maxf(heel, maxf(by[Bounce.HEEL], by[Bounce.HEEL2]))
		if minf(by[Bounce.HEEL], by[Bounce.HEEL2]) < 0.001:
			flat += 1
		for k: int in [Bounce.FORE, Bounce.UP, Bounce.TRAVEL, Bounce.AIR]:
			step = maxf(step, absf(by[k] - before[k]))
		before = by
	var fore: float = (0.065 if springy else 0.045) * Bounce.amount
	t.ok(high.x > 0.8 * fore and low.x < -0.8 * fore, "%s goes %.3f to %.3f" % [who, low.x, high.x])
	t.ok(high.x <= 0.0701 and low.x >= -0.0701, "%s is drawn within 7 cm" % who)
	var up: float = high.y - low.y
	t.ok(up > (0.02 if springy else 0.01) * Bounce.amount
			and up < (0.035 if springy else 0.02) * Bounce.amount,
			"%s goes %.3f up and down" % [who, up])
	t.ok(heel > 0.15 * Bounce.amount and heel < 0.5 * Bounce.amount, "%s turns a heel up %.2f" % [who, heel])
	t.ok(not springy or flat == 0, "%s never has a foot flat: %d" % [who, flat])
	t.ok(step < 0.025, "%s moves %.3f a tick at the most" % [who, step])


# Into a strike it goes before the strike can touch, and comes back after it.
func _strikes(t: Check) -> void:
	for start: float in [12.0, 6.0, 3.0]:
		var bounce := Bounce.new()
		for tick: int in 100:
			_laid(bounce, _fighter("idle"), true, tick)
		var was: float = _laid(bounce, _fighter("idle"), true, 100)[Bounce.FORE]
		var gone: float = minf(4.0, floorf(start * 0.5))
		var first: float = 0.0
		var left: float = 0.0
		var off: float = 0.0
		for into: int in range(1, 12):
			var by: PackedFloat32Array = _laid(bounce, _fighter("attack", {"attack": "a"}), true,
					100 + into, into, start)
			if into == 1:
				first = absf(by[Bounce.FORE] - was)
			off = maxf(off, absf(by[Bounce.FORE] - was * maxf(1.0 - into / gone, 0.0)))
			if into >= gone:
				left = maxf(left, _most(by))
		t.ok(first <= absf(was) / gone + 0.0001,
				"not all at once: %.4f of %.3f" % [first, was])
		t.ok(off < 0.0001, "an even part of it at every tick, off by %.4f" % off)
		t.ok(left == 0.0, "gone %d ticks into a strike that touches at %d" % [int(gone), int(start)])
		# The next strike of a chain starts from nothing.
		t.ok(_most(_laid(bounce, _fighter("attack", {"attack": "b"}), true, 112, 0.0, start)) == 0.0,
				"and nothing in the strike after it")
	var bounce := Bounce.new()
	for tick: int in 100:
		_laid(bounce, _fighter("idle"), true, tick)
	for tick: int in range(101, 130):
		_laid(bounce, _fighter("attack", {"attack": "a"}), true, tick, tick - 100)
	var early: float = 0.0
	var whole: float = 0.0
	for tick: int in range(130, 300):
		var far: float = absf(_laid(bounce, _fighter("idle"), true, tick)[Bounce.FORE])
		if tick < 134:
			early = maxf(early, far)
		whole = maxf(whole, far)
	t.ok(early < 0.025 * Bounce.amount and whole > 0.05 * Bounce.amount, "it comes in, not at once: %.3f, then %.3f" % [early, whole])


func _states(t: Check) -> void:
	for action: String in ["duck", "run", "stagger", "lie", "air"]:
		var bounce := Bounce.new()
		var most: float = 0.0
		for tick: int in 40:
			most = maxf(most, _most(_laid(bounce, _fighter(action), true, tick)))
		t.ok(most == 0.0, "none in " + action)
	_leaves(t)
	t.ok(_most(_laid(Bounce.new(), _fighter("idle", {"scene": true}), true, 5)) == 0.0,
			"none in a scene")
	var ways: Array[float] = []
	for action: String in ["idle", "guard"]:
		var bounce := Bounce.new()
		var most: float = 0.0
		for tick: int in 600:
			most = maxf(most, absf(_laid(bounce, _fighter(action), true, tick)[Bounce.FORE]))
		ways.append(most)
	t.ok(ways[1] < 0.25 * ways[0] and ways[1] > 0.02 * ways[0],
			"guarding it all but stops: %.4f of %.4f" % [ways[1], ways[0]])
	var one := Bounce.new()
	var two := Bounce.new()
	var same := Bounce.new()
	var alike: bool = true
	var apart: bool = false
	for tick: int in 300:
		var first: PackedFloat32Array = _laid(one, _fighter("idle"), true, tick)
		alike = alike and first == _laid(same, _fighter("idle"), true, tick)
		apart = apart or first != _laid(two, _fighter("idle", {"who": 1}), true, tick)
	t.ok(alike, "the same ticks give the same bounce")
	t.ok(apart, "two of one fighter are not in step")


# From a bounce that is going: what he does next is rid of it in time, and on
# the very first tick if it takes him off his feet.
func _leaves(t: Check) -> void:
	var ways: Array = [["duck", 0, Bounce.OUT], ["run", 0, Bounce.OUT], ["stagger", 0, Bounce.OUT],
			["lie", 0, 0.0], ["air", 0, 0.0], ["launched", 0, 0.0], ["fall", 0, 0.0],
			["held", 0, 0.0], ["stagger", 4000, 0.0]]
	for way: Array in ways:
		var bounce := Bounce.new()
		var going: float = 0.0
		for tick: int in 100:
			going = maxf(going, _most(_laid(bounce, _fighter("idle"), true, tick)))
		var most: float = 0.0
		for tick: int in range(100, 140):
			var by: PackedFloat32Array = _laid(bounce, _fighter(way[0], {"y": way[1]}), true, tick)
			if tick - 100 >= way[2]:
				most = maxf(most, _most(by))
		t.ok(going > 0.0 and most == 0.0, "from a bounce into %s at %d: %.4f left after %d ticks"
				% [way[0], way[1], most, int(way[2])])

