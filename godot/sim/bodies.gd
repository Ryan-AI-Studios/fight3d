# Bodies are upright cylinders: they stay apart and inside the solid arena edge.
# Every correction treats both fighters alike, whichever is listed first.
extends RefCounted

const Fx := preload("res://sim/fx.gd")

## Most angle steps tried to separate two fighters pinned on the edge.
const SLIDE_STEPS: int = 256


static func resolve(first: Dictionary, second: Dictionary, rules: Dictionary,
		old_dx: int, old_dz: int, view: int) -> void:
	var limit: int = int(rules.arena.radius) - int(rules.movement.body_radius)
	var need: int = 2 * int(rules.movement.body_radius)
	if old_dx == 0 and old_dz == 0:
		# No earlier offset: part along the screen, in the order the fighters give.
		var order: int = _order(first, second)
		old_dx = order * Fx.cosine(view)
		old_dz = order * Fx.sine(view)
	# A fighter running past goes through the other one.
	if int(first.pass_ticks) > 0 or int(second.pass_ticks) > 0:
		_clamp(first, limit)
		_clamp(second, limit)
		return
	_push(first, second, need, old_dx, old_dz, true, true)
	var first_pinned: bool = _clamp(first, limit)
	var second_pinned: bool = _clamp(second, limit)
	if not overlaps(first, second, need):
		return
	# Against the edge, the free fighter gives way.
	if first_pinned != second_pinned:
		_push(first, second, need, old_dx, old_dz, second_pinned, first_pinned)
		_clamp(first, limit)
		_clamp(second, limit)
	if overlaps(first, second, need):
		_slide(first, second, need, limit, old_dx, old_dz)


# +1 or -1, and the opposite when the fighters are listed the other way round.
# +1 means the second belongs to the screen right of the first. Fighters equal
# in all of this are interchangeable, so either answer treats them alike.
static func _order(first: Dictionary, second: Dictionary) -> int:
	for key: String in ["side", "x", "z", "facing"]:
		var difference: int = int(first[key]) - int(second[key])
		if difference != 0:
			# A side of +1 says the opponent is to the right.
			return signi(difference) if key == "side" else -signi(difference)
	return 1


static func overlaps(first: Dictionary, second: Dictionary, need: int) -> bool:
	var dx: int = int(second.x) - int(first.x)
	var dz: int = int(second.z) - int(first.z)
	return dx * dx + dz * dz < need * need


# Moves the fighters apart along the line between them: half each, or all to one.
static func _push(first: Dictionary, second: Dictionary, need: int, old_dx: int, old_dz: int,
		move_first: bool, move_second: bool) -> void:
	if not overlaps(first, second, need):
		return
	var dx: int = int(second.x) - int(first.x)
	var dz: int = int(second.z) - int(first.z)
	if dx == 0 and dz == 0:
		# On the same spot: part the way they stood a tick ago.
		dx = old_dx
		dz = old_dz
	var length: int = maxi(Fx.isqrt(dx * dx + dz * dz), 1)
	var across: int = int(second.x) - int(first.x)
	var along: int = int(second.z) - int(first.z)
	var gap: int = need - Fx.isqrt(across * across + along * along)
	if move_first and move_second:
		gap = (gap + 1) >> 1
	var shift_x: int = _away(dx * gap, length)
	var shift_z: int = _away(dz * gap, length)
	if move_first:
		first.x = int(first.x) - shift_x
		first.z = int(first.z) - shift_z
	if move_second:
		second.x = int(second.x) + shift_x
		second.z = int(second.z) + shift_z


# Divides by a positive number, rounding away from zero.
static func _away(value: int, divisor: int) -> int:
	@warning_ignore("integer_division")
	var result: int = (absi(value) + divisor - 1) / divisor
	return signi(value) * result


# Keeps a fighter inside the edge. Returns true if it is pressed against it.
static func _clamp(fighter: Dictionary, limit: int) -> bool:
	var x: int = fighter.x
	var z: int = fighter.z
	var square: int = x * x + z * z
	if square <= limit * limit:
		return square >= (limit - 100) * (limit - 100)
	# The length rounded up, then toward zero: never outside.
	var length: int = Fx.isqrt(square - 1) + 1
	@warning_ignore("integer_division")
	fighter.x = x * limit / length
	@warning_ignore("integer_division")
	fighter.z = z * limit / length
	return true


# Both against the edge: slide them opposite ways round it until they are clear.
static func _slide(first: Dictionary, second: Dictionary, need: int, limit: int,
		old_dx: int, old_dz: int) -> void:
	var cross: int = int(first.x) * int(second.z) - int(first.z) * int(second.x)
	if cross == 0:
		cross = int(first.x) * old_dz - int(first.z) * old_dx
	# Both on one line from the center: only the fighters' own order is left.
	var turn: int = signi(cross) if cross != 0 else _order(first, second)
	var a: Array[int] = [first.x, first.z]
	var b: Array[int] = [second.x, second.z]
	for steps: int in range(1, SLIDE_STEPS):
		var there: Array[int] = Fx.rotate(a[0], a[1], -turn * steps)
		var here: Array[int] = Fx.rotate(b[0], b[1], turn * steps)
		first.x = there[0]
		first.z = there[1]
		second.x = here[0]
		second.z = here[1]
		_clamp(first, limit)
		_clamp(second, limit)
		if not overlaps(first, second, need):
			return
