# Exact integer math for the simulation. Every result is the same on every machine.
# 64-bit integers wrap silently, so each function states the range it supports.
extends RefCounted

const TABLE := preload("res://sim/sine_table.gd")

const TURN: int = 4096
const HALF_TURN: int = 2048
const QUARTER_TURN: int = 1024
const MASK: int = TURN - 1
## Sine and cosine of one, as stored in the table.
const SCALE: int = 16384
## Largest coordinate that angle_of and rotate accept, in either direction.
const COORD_LIMIT: int = 1 << 47


## Rounds to the nearest integer, halves away from zero, so that
## div_round(-a, b) == -div_round(a, b). A zero divisor gives 0.
## Both arguments must be above the smallest 64-bit integer.
static func div_round(value: int, divisor: int) -> int:
	if divisor == 0:
		return 0
	@warning_ignore("integer_division")
	var quotient: int = value / divisor
	var rest: int = absi(value % divisor)
	# Written without doubling the rest, which could overflow.
	if rest >= absi(divisor) - rest:
		quotient += 1 if (value < 0) == (divisor < 0) else -1
	return quotient


## Square root rounded down. Accepts any integer; negatives give 0.
static func isqrt(value: int) -> int:
	if value <= 0:
		return 0
	var rest: int = value
	var root: int = 0
	var bit: int = 1 << 62
	while bit > rest:
		bit >>= 2
	while bit != 0:
		if rest >= root + bit:
			rest -= root + bit
			root = (root >> 1) + bit
		else:
			root >>= 1
		bit >>= 2
	return root


## Sine of an angle in steps, scaled by SCALE. Accepts any integer.
static func sine(angle: int) -> int:
	var step: int = angle & MASK
	var sign_of: int = 1
	if step >= HALF_TURN:
		step -= HALF_TURN
		sign_of = -1
	if step > QUARTER_TURN:
		step = HALF_TURN - step
	return sign_of * TABLE.QUARTER[step]


## Cosine of an angle in steps, scaled by SCALE. Accepts any integer.
static func cosine(angle: int) -> int:
	return sine((angle & MASK) + QUARTER_TURN)


## Heading of the vector (x, z) as a step from 0 to TURN - 1, at most one step
## off. Step 0 is +x and step QUARTER_TURN is +z. A zero vector gives 0.
## Both coordinates must be within COORD_LIMIT.
static func angle_of(x: int, z: int) -> int:
	if x == 0 and z == 0:
		return 0
	var ax: int = absi(x)
	var az: int = absi(z)
	# Find the last first-quadrant table direction that is not past (ax, az).
	var low: int = 0
	var high: int = QUARTER_TURN
	while low < high:
		var middle: int = (low + high + 1) >> 1
		if _side(middle, ax, az) >= 0:
			low = middle
		else:
			high = middle - 1
	if low < QUARTER_TURN and -_side(low + 1, ax, az) < _side(low, ax, az):
		low += 1
	if x < 0:
		low = HALF_TURN - low
	if z < 0:
		low = -low
	return low & MASK


## Positive when (x, z) lies past the table direction, toward +z.
static func _side(step: int, x: int, z: int) -> int:
	return TABLE.QUARTER[QUARTER_TURN - step] * z - TABLE.QUARTER[step] * x


## Shortest signed turn from one angle to another, from -HALF_TURN to
## HALF_TURN - 1. An exact half turn is reported as -HALF_TURN.
static func angle_diff(from: int, to: int) -> int:
	return (((to & MASK) - (from & MASK) + HALF_TURN) & MASK) - HALF_TURN


## Moves value toward target by at most step. A negative step counts as 0.
## All arguments must be within 2^62 of zero.
static func approach(value: int, target: int, step: int) -> int:
	var limit: int = maxi(step, 0)
	if value < target:
		return mini(value + limit, target)
	return maxi(value - limit, target)


## Turns (x, z) by an angle and returns [x, z].
## Both coordinates must be within COORD_LIMIT.
static func rotate(x: int, z: int, angle: int) -> Array[int]:
	var c: int = cosine(angle)
	var s: int = sine(angle)
	return [div_round(x * c - z * s, SCALE), div_round(x * s + z * c, SCALE)]
