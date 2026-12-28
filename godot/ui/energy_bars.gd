# The three segments under a health bar. A full one is brighter than one filling.
extends Control

const SEGMENTS: int = 3
## Units of Energy in a segment, as the rules count it.
const SEGMENT: int = 100
const GAP: float = 6.0
const HEIGHT: float = 12.0
const BACK := Color(0.07, 0.08, 0.12)
const FILLING: float = 0.45

var _fills: Array[ColorRect] = []
var _color: Color
var _width: float
var _mirrored: bool


## Player 2's fills run from the right, toward the clock, as the mirror of 1's.
func build(at: Vector2, width: float, color: Color, mirrored: bool) -> void:
	position = at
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


func show_energy(energy: int) -> void:
	for i: int in SEGMENTS:
		var part: float = clampf(float(energy - i * SEGMENT) / SEGMENT, 0.0, 1.0)
		var fill: ColorRect = _fills[i]
		var place: int = SEGMENTS - 1 - i if _mirrored else i
		fill.size.x = _width * part
		fill.position.x = place * (_width + GAP) + (_width - fill.size.x if _mirrored else 0.0)
		fill.color = _color.lightened(0.25) if part >= 1.0 else _color.darkened(1.0 - FILLING)


func shown() -> Array:
	return _fills.map(func(fill: ColorRect) -> float: return snappedf(fill.size.x / _width, 0.001))
