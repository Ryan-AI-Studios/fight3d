# Neither player is treated differently, and nobody leaves or overlaps.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")

const RIM: int = 86500

var k := Kit.new()


func run(t: Check) -> void:
	_mirrored(t)
	_swapped(t)
	_soak(t)


static func _mirror(word: int) -> int:
	var result: int = word & ~(InputWord.LEFT | InputWord.RIGHT)
	if word & InputWord.LEFT != 0:
		result |= InputWord.RIGHT
	if word & InputWord.RIGHT != 0:
		result |= InputWord.LEFT
	return result


func _mirrored(t: Check) -> void:
	k.reset()
	k.seed_with(11)
	var bad: int = -1
	for tick: int in 4000:
		var word: int = k.random_word(0)
		k.hold(word, _mirror(word))
		var a: Dictionary = k.fighter(0)
		var b: Dictionary = k.fighter(1)
		var same: bool = b.x == -a.x and b.y == a.y and b.z == a.z and b.action == a.action \
				and b.facing == ((2048 - int(a.facing)) & 4095) and b.side == -int(a.side) \
				and b.held == a.held and k.state.view == 0
		if not same and bad < 0:
			bad = tick
	t.equal(bad, -1, "first tick where mirrored inputs gave an unmirrored match")


func _swapped(t: Check) -> void:
	for match_seed: int in [3, 5, 9]:
		var other := Kit.new()
		k.reset()
		other.reset()
		k.seed_with(match_seed)
		k.place(0, -20000 - match_seed * 137, match_seed * 911)
		other.state.fighters = k.state.fighters.duplicate(true)
		other.state.fighters.reverse()
		var bad: int = -1
		var turned: bool = false
		for tick: int in 3000:
			var first: int = k.random_word(0)
			var second: int = k.random_word(1)
			k.hold(first, second)
			other.hold(second, first)
			turned = turned or k.state.view != 0
			if bad < 0 and (other.state.view != k.state.view or other.fighter(0) != k.fighter(1)
					or other.fighter(1) != k.fighter(0)):
				bad = tick
		t.equal(bad, -1, "first tick where swapping players changed match %d" % match_seed)
		t.ok(turned, "the view turned in match %d" % match_seed)


func _soak(t: Check) -> void:
	k.reset()
	k.seed_with(2027)
	var outside: int = 0
	var overlapping: int = 0
	var at_rim: int = 0
	var touching: int = 0
	var airborne: int = 0
	for tick: int in 20000:
		k.hold(k.random_word(0), k.random_word(1))
		var a: Dictionary = k.fighter(0)
		var b: Dictionary = k.fighter(1)
		for f: Dictionary in [a, b]:
			var square: int = f.x * f.x + f.z * f.z
			outside += int(square > RIM * RIM)
			at_rim += int(square > (RIM - 100) * (RIM - 100))
			airborne += int(f.y > 0)
		var gap: int = (b.x - a.x) ** 2 + (b.z - a.z) ** 2
		overlapping += int(gap < 7000 * 7000)
		touching += int(gap < 7100 * 7100)
	t.equal([outside, overlapping], [0, 0], "ticks outside the arena or overlapping")
	t.ok(at_rim > 100 and touching > 100 and airborne > 100,
			"the run met the edge %d times, the other body %d and the air %d" % [at_rim, touching, airborne])
