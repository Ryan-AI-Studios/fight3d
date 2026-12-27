extends RefCounted

const Fx := preload("res://sim/fx.gd")
const Check := preload("res://tests/check.gd")

const BIG: int = 9223372036854775807
const LIMIT: int = Fx.COORD_LIMIT


func run(t: Check) -> void:
	_division(t)
	_roots(t)
	_table(t)
	_angles(t)
	_turning(t)


func _division(t: Check) -> void:
	# [value, divisor, expected]
	for case: Array in [[7, 2, 4], [5, 2, 3], [4, 3, 1], [5, 3, 2], [1, 2, 1], [1, 3, 0], [0, 5, 0],
			[6, 3, 2], [BIG, 1, BIG], [BIG, BIG, 1], [BIG, 2, 4611686018427387904],
			[BIG >> 1, BIG, 0], [(BIG >> 1) + 1, BIG, 1], [5, 0, 0], [0, 0, 0]]:
		var value: int = case[0]
		var divisor: int = case[1]
		var expected: int = case[2]
		var name: String = "div_round(%d, %d)" % [value, divisor]
		t.equal(Fx.div_round(value, divisor), expected, name)
		t.equal(Fx.div_round(-value, divisor), -expected, name + " negated value")
		t.equal(Fx.div_round(value, -divisor), -expected, name + " negated divisor")
		t.equal(Fx.div_round(-value, -divisor), expected, name + " both negated")


func _roots(t: Check) -> void:
	for value: int in 3000:
		var root: int = Fx.isqrt(value)
		t.ok(root * root <= value and (root + 1) * (root + 1) > value, "isqrt(%d) = %d" % [value, root])
	# The largest root whose square fits in 64 bits.
	var top: int = 3037000499
	t.equal(Fx.isqrt(BIG), top, "isqrt of the largest integer")
	for root: int in [1000, 65535, 65536, 2147483647, top]:
		t.equal(Fx.isqrt(root * root), root, "exact square of %d" % root)
		t.equal(Fx.isqrt(root * root - 1), root - 1, "below the square of %d" % root)
	t.equal(Fx.isqrt(-1), 0, "isqrt of a negative")
	t.equal(Fx.isqrt(-BIG), 0, "isqrt of a huge negative")


func _table(t: Check) -> void:
	t.equal(Fx.TABLE.QUARTER.size(), Fx.QUARTER_TURN + 1, "table size")
	t.equal(Fx.sine(0), 0, "sine 0")
	t.equal(Fx.sine(1024), Fx.SCALE, "sine quarter turn")
	t.equal(Fx.sine(2048), 0, "sine half turn")
	t.equal(Fx.sine(3072), -Fx.SCALE, "sine three quarters")
	t.equal(Fx.sine(512), 11585, "sine eighth turn")
	t.equal(Fx.cosine(0), Fx.SCALE, "cosine 0")
	t.equal(Fx.cosine(2048), -Fx.SCALE, "cosine half turn")
	for angle: int in Fx.TURN:
		var s: int = Fx.sine(angle)
		var c: int = Fx.cosine(angle)
		t.ok(Fx.sine(-angle) == -s, "sine is odd at %d" % angle)
		t.ok(Fx.sine(angle + Fx.HALF_TURN) == -s, "half turn flips sine at %d" % angle)
		t.ok(Fx.cosine(-angle) == c, "cosine is even at %d" % angle)
		t.ok(absi(s * s + c * c - Fx.SCALE * Fx.SCALE) <= 2 * Fx.SCALE, "unit length at %d" % angle)
	for angle: int in [-BIG - 1, -BIG, -4097, 4097, BIG]:
		t.equal(Fx.sine(angle), Fx.sine(angle & Fx.MASK), "sine wraps %d" % angle)
		t.equal(Fx.cosine(angle), Fx.cosine(angle & Fx.MASK), "cosine wraps %d" % angle)


# True when (x, z) lies between the table directions one step each side of angle.
func _within_one_step(x: int, z: int, angle: int) -> bool:
	var after_lower: int = Fx.cosine(angle - 1) * z - Fx.sine(angle - 1) * x
	var before_upper: int = Fx.sine(angle + 1) * x - Fx.cosine(angle + 1) * z
	var ahead: int = Fx.cosine(angle) * x + Fx.sine(angle) * z
	return after_lower >= 0 and before_upper >= 0 and ahead > 0


func _angles(t: Check) -> void:
	for radius: int in [1, 100, 10000, 1000003, LIMIT >> 14]:
		for angle: int in Fx.TURN:
			var x: int = Fx.cosine(angle) * radius
			var z: int = Fx.sine(angle) * radius
			var found: int = Fx.angle_of(x, z)
			t.ok(absi(Fx.angle_diff(angle, found)) <= 1, "angle_of(%d, %d) = %d, near %d" % [x, z, found, angle])
	# Small vectors, where the true direction falls between steps.
	for x: int in range(-40, 41):
		for z: int in range(-40, 41):
			if x != 0 or z != 0:
				t.ok(_within_one_step(x, z, Fx.angle_of(x, z)), "angle_of(%d, %d)" % [x, z])
	for x: int in [-LIMIT, -LIMIT + 1, -1, 1, LIMIT - 1, LIMIT]:
		for z: int in [-LIMIT, -3, 3, LIMIT]:
			t.ok(_within_one_step(x, z, Fx.angle_of(x, z)), "angle_of at the limit (%d, %d)" % [x, z])
	t.equal(Fx.angle_of(0, 0), 0, "zero vector")
	t.equal(Fx.angle_of(5, 0), 0, "+x")
	t.equal(Fx.angle_of(0, 5), 1024, "+z")
	t.equal(Fx.angle_of(-5, 0), 2048, "-x")
	t.equal(Fx.angle_of(0, -5), 3072, "-z")
	t.equal(Fx.angle_of(LIMIT, LIMIT), 512, "diagonal")


func _turning(t: Check) -> void:
	# [from, to, expected]
	for case: Array in [[0, 0, 0], [0, 1, 1], [1, 0, -1], [4095, 0, 1], [0, 4095, -1], [0, 2047, 2047],
			[0, 2048, -2048], [2048, 0, -2048], [-1, 1, 2], [8192, -4096, 0], [BIG, -BIG - 1, 1]]:
		var from: int = case[0]
		var to: int = case[1]
		var expected: int = case[2]
		t.equal(Fx.angle_diff(from, to), expected, "angle_diff(%d, %d)" % [from, to])
	var far: int = 1 << 62
	# [value, target, step, expected]
	for case: Array in [[0, 10, 3, 3], [9, 10, 3, 10], [0, -10, 3, -3], [-9, -10, 3, -10], [5, 5, 3, 5],
			[0, 10, 0, 0], [0, 10, -3, 0], [-far, far, far, 0], [far, -far, far, 0], [-far, -far, far, -far]]:
		var value: int = case[0]
		var target: int = case[1]
		var step: int = case[2]
		var expected: int = case[3]
		t.equal(Fx.approach(value, target, step), expected, "approach(%d, %d, %d)" % [value, target, step])
	t.equal(Fx.rotate(10000, 0, 1024), [0, 10000] as Array[int], "quarter turn")
	t.equal(Fx.rotate(10000, 0, -1024), [0, -10000] as Array[int], "quarter turn back")
	t.equal(Fx.rotate(3, -7, 2048), [-3, 7] as Array[int], "half turn")
	t.equal(Fx.rotate(LIMIT, -LIMIT, 1024), [LIMIT, LIMIT] as Array[int], "quarter turn at the limit")
	t.equal(Fx.rotate(LIMIT, LIMIT, 512)[0], 0, "diagonal at the limit")
	for angle: int in range(-4096, 4096, 7):
		var there: Array[int] = Fx.rotate(12345, -6789, angle)
		var mirrored: Array[int] = Fx.rotate(-12345, 6789, angle)
		t.ok(mirrored[0] == -there[0] and mirrored[1] == -there[1], "rotation is symmetrical at %d" % angle)
