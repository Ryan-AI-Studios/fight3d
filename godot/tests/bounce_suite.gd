# The ready bounce: how far it goes, when it goes and that it is gone in a move.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Bounce := preload("res://view/bounce.gd")


func run(t: Check) -> void:
	for own: Dictionary in [{"name": "Shihou"}, {"name": "Itsuki"}]:
		_standing(t, own)
	_leaving(t)
	_states(t)


static func _fighter(action: String, more: Dictionary = {}) -> Dictionary:
	var fighter := {"action": action, "attack": "", "y": 0, "who": 0, "health": 1000}
	fighter.merge(more, true)
	return fighter


static func _shape() -> Dictionary:
	return {"hip": 0.8, "lean": 0.1, "hand": Vector3(0.3, 1.0, 0.0), "blade": Vector3.RIGHT,
			"feet": [Vector3(0.2, 0.031, -0.1), Vector3(-0.2, 0.031, 0.1)]}


static func _laid(bounce: Bounce, fighter: Dictionary, own: Dictionary, tick: int) -> Dictionary:
	var shape: Dictionary = _shape()
	bounce.lay(shape, fighter, own, float(tick))
	return shape


# Twenty seconds of standing: how far forward and back, up and down, the heels.
func _standing(t: Check, own: Dictionary) -> void:
	var springy: bool = own.name == "Shihou"
	var bounce := Bounce.new()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var heel: float = 0.0
	var flat: int = 0
	var step: float = 0.0
	var before: Dictionary = _laid(bounce, _fighter("idle"), own, 0)
	for tick: int in range(1, 1200):
		var shape: Dictionary = _laid(bounce, _fighter("idle"), own, tick)
		var at := Vector2(shape.get("drive", 0.0), shape.hip)
		low = low.min(at)
		high = high.max(at)
		var lifts: Array[float] = [sin(bounce.turned[0].y) * 0.13, sin(bounce.turned[1].y) * 0.13]
		heel = maxf(heel, maxf(lifts[0], lifts[1]))
		if minf(lifts[0], lifts[1]) < 0.001:
			flat += 1
		step = maxf(step, absf(at.x - float(before.get("drive", 0.0))))
		step = maxf(step, (shape.hand as Vector3).distance_to(before.hand))
		before = shape
	var fore: float = 0.065 if springy else 0.045
	t.ok(high.x > 0.8 * fore and low.x < -0.8 * fore, "%s goes %.3f to %.3f" % [own.name, low.x, high.x])
	t.ok(high.x <= 0.0701 and low.x >= -0.0701, "%s is drawn within 7 cm" % own.name)
	var up: float = high.y - low.y
	t.ok(up > (0.02 if springy else 0.01) and up < (0.035 if springy else 0.02),
			"%s goes %.3f up and down" % [own.name, up])
	t.ok(heel > 0.025 and heel < 0.065, "%s lifts a heel %.3f" % [own.name, heel])
	t.ok(not springy or flat == 0, "%s never has a foot flat: %d" % [own.name, flat])
	t.ok(step < 0.025, "%s moves %.3f a tick at the most" % [own.name, step])


# A move takes it away over a few ticks, and it comes back over about fifteen.
func _leaving(t: Check) -> void:
	var own := {"name": "Shihou"}
	var bounce := Bounce.new()
	for tick: int in 100:
		_laid(bounce, _fighter("idle"), own, tick)
	var past: float = _laid(bounce, _fighter("idle"), own, 100).get("drive", 0.0)
	var most: float = 0.0
	var shape: Dictionary = {}
	for tick: int in range(101, 130):
		shape = _laid(bounce, _fighter("attack", {"attack": "x"}), own, tick)
		most = maxf(most, absf(float(shape.get("drive", 0.0)) - past))
		past = shape.get("drive", 0.0)
	t.ok(most < 0.03, "no jump into a move: %.3f a tick" % most)
	t.ok(shape.hand == _shape().hand and shape.feet == _shape().feet
			and float(shape.get("drive", 0.0)) == 0.0, "and nothing of it in one")
	var whole: float = 0.0
	var early: float = 0.0
	for tick: int in range(130, 300):
		var out: Dictionary = _laid(bounce, _fighter("idle"), own, tick)
		var far: float = absf(out.get("drive", 0.0))
		if tick < 134:
			early = maxf(early, far)
		whole = maxf(whole, far)
	t.ok(early < 0.025 and whole > 0.05, "it comes in, not at once: %.3f, then %.3f" % [early, whole])


func _states(t: Check) -> void:
	var own := {"name": "Shihou"}
	for action: String in ["duck", "run", "stagger", "lie", "air"]:
		var bounce := Bounce.new()
		var shape: Dictionary = {}
		for tick: int in 40:
			shape = _laid(bounce, _fighter(action), own, tick)
		t.ok(shape.hand == _shape().hand and shape.hip == _shape().hip, "none in " + action)
	var copy: Dictionary = _shape()
	Bounce.new().lay(copy, _fighter("idle"), own, -INF)
	t.ok(copy == _shape(), "none without the view's tick, as in a scene")
	var ways: Array[float] = []
	for action: String in ["idle", "guard"]:
		var bounce := Bounce.new()
		var most: float = 0.0
		for tick: int in 600:
			most = maxf(most, absf(_laid(bounce, _fighter(action), own, tick).get("drive", 0.0)))
		ways.append(most)
	t.ok(ways[1] < 0.25 * ways[0], "guarding it all but stops: %.3f" % ways[1])
	var one := Bounce.new()
	var two := Bounce.new()
	var same := Bounce.new()
	var again: Dictionary = {}
	var apart: bool = false
	for tick: int in 300:
		var first: Dictionary = _laid(one, _fighter("idle"), own, tick)
		again = _laid(same, _fighter("idle"), own, tick)
		t.ok(first == again, "the same tick gives the same pose")
		apart = apart or first != _laid(two, _fighter("idle", {"who": 1}), own, tick)
	t.ok(apart, "two of one fighter are not in step")
