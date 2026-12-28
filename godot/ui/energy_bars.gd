# The three segments under a health bar. A full one is brighter than one filling.
extends Control

const SEGMENTS: int = 3
## Units of Energy in a segment, as the rules count it.
const SEGMENT: int = 100
const GAP: float = 6.0
const HEIGHT: float = 12.0
const BACK := Color(0.07, 0.08, 0.12)
const FILLING: float = 0.45
## Sideways places of a refused press's short shake, a tick each.
const SHAKE: Array[float] = [7.0, -6.0, 5.0, -4.0, 3.0, -2.0, 1.0]

var _fills: Array[ColorRect] = []
var _color: Color
var _width: float
var _mirrored: bool
var _at: float
var _shaking: int = SHAKE.size()
var _glow := ColorRect.new()


## Player 2's fills run from the right, toward the clock, as the mirror of 1's.
func build(at: Vector2, width: float, color: Color, mirrored: bool) -> void:
	position = at
	_at = at.x
	# A soft, still light behind a full bar.
	_glow.position = Vector2(-5.0, -5.0)
	_glow.size = Vector2(width + 10.0, HEIGHT + 10.0)
	_glow.color = Color(color.lightened(0.5), 0.35)
	_glow.visible = false
	add_child(_glow)
	_color = color
	_mirrored = mirrored
	_width = (width - GAP * (SEGMENTS - 1)) / SEGMENTS
	for i: int in SEGMENTS:
		var place: int = SEGMENTS - 1 - i if mirrored else i
		var back := ColorRect.new()
		back.position = Vector2(place * (_width + GAP), 0.0)
		back.size = Vector2(_width, HEIGHT)
		back.color = BACK
		add_child(back)
		var fill := ColorRect.new()
		fill.position = back.position
		fill.size = Vector2(0.0, HEIGHT)
		add_child(fill)
		_fills.append(fill)


## A move was asked for and there was not the Energy: a shake and nothing else.
func refuse() -> void:
	_shaking = 0


## Once per tick.
func show_energy(energy: int) -> void:
	position.x = _at + (SHAKE[_shaking] if _shaking < SHAKE.size() else 0.0)
	_shaking = mini(_shaking + 1, SHAKE.size())
	_glow.visible = energy >= SEGMENTS * SEGMENT
	for i: int in SEGMENTS:
		var part: float = clampf(float(energy - i * SEGMENT) / SEGMENT, 0.0, 1.0)
		var fill: ColorRect = _fills[i]
		var place: int = SEGMENTS - 1 - i if _mirrored else i
		fill.size.x = _width * part
		fill.position.x = place * (_width + GAP) + (_width - fill.size.x if _mirrored else 0.0)
		fill.color = _color.lightened(0.25) if part >= 1.0 else _color.darkened(1.0 - FILLING)


func shown() -> Array:
	return _fills.map(func(fill: ColorRect) -> float: return snappedf(fill.size.x / _width, 0.001))
