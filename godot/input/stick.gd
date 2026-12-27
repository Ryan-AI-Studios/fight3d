# Turns a stick position into eight equal directions, with a dead zone and hysteresis.
extends RefCounted

const DEAD_ZONE: float = 0.25
const RELEASE_ZONE: float = 0.22
# A held direction is kept this far past the edge of its slice.
const HYSTERESIS_DEGREES: float = 6.0
const NEUTRAL: int = -1
var position: Vector2 = Vector2.ZERO
var sector: int = NEUTRAL
# The furthest the stick went since the last tick, so a quick flick still counts.
var _peak: Vector2 = Vector2.ZERO


func move(axis_is_x: bool, value: float) -> void:
	if axis_is_x:
		position.x = value
	else:
		position.y = value
	if position.length() > _peak.length():
		_peak = position


static func slice(at: Vector2, held: int) -> int:
	if at.length() < (DEAD_ZONE if held == NEUTRAL else RELEASE_ZONE):
		return NEUTRAL
	var degrees: float = fposmod(rad_to_deg(at.angle()), 360.0)
	if held != NEUTRAL:
		var away: float = absf(fposmod(degrees - held * 45.0 + 180.0, 360.0) - 180.0)
		if away <= 22.5 + HYSTERESIS_DEGREES:
			return held
	return posmod(roundi(degrees / 45.0), 8)


# Call once per tick. Returns the direction names held during that tick.
func sample() -> PackedStringArray:
	var next: int = slice(position, sector)
	var shown: int = next
	if next == NEUTRAL and sector == NEUTRAL:
		shown = slice(_peak, NEUTRAL)
	sector = next
	_peak = position
	return names(shown)


# Slices run clockwise from right, because stick y grows downward.
static func names(at: int) -> PackedStringArray:
	var result := PackedStringArray()
	if at == NEUTRAL:
		return result
	if at == 7 or at <= 1:
		result.append("right")
	if at >= 1 and at <= 3:
		result.append("down")
	if at >= 3 and at <= 5:
		result.append("left")
	if at >= 5:
		result.append("up")
	return result
