# Counts flashing as photosensitivity guidance does: a change of relative
# luminance of a tenth or more, then back, over a large part of the picture. A
# flash is a pair of such opposing changes, and more than three in a second is
# the limit. Feed it one picture a tick. Not a suite.
extends RefCounted

const CHANGE: float = 0.1
## A change between two pictures both brighter than this does not count.
const BRIGHT: float = 0.8
## Pixels changing the same way within this many ticks are one change.
const TOGETHER: int = 6
const SECOND: int = 60

## The ticks on which the picture changed one way, having last changed the other.
var changes := PackedInt32Array()
## The largest share of the picture that changed the same way at once.
var widest: float = 0.0
var _area: float
var _bright: float
var _tick: int = 0
var _way: int = 0
var _extreme := PackedFloat32Array()
var _going := PackedInt32Array()
var _when := PackedInt32Array()


## area is the share of the picture that must change. A signal that is not a
## luminance, such as what effects add to it, takes bright INF.
func _init(area: float, bright: float = BRIGHT) -> void:
	_area = area
	_bright = bright


func add(values: PackedFloat32Array) -> void:
	if _extreme.is_empty():
		_extreme = values.duplicate()
		_going.resize(values.size())
		_when.resize(values.size())
		_tick += 1
		return
	var up: int = 0
	var down: int = 0
	for i: int in values.size():
		var value: float = values[i]
		var from: float = _extreme[i]
		var way: int = _going[i]
		if value - from >= CHANGE and way != 1 and from < _bright:
			_turn(i, 1, value)
		elif from - value >= CHANGE and way != -1 and value < _bright:
			_turn(i, -1, value)
		elif (way == 1 and value > from) or (way == -1 and value < from):
			_extreme[i] = value
		if _going[i] != 0 and _tick - _when[i] < TOGETHER:
			if _going[i] == 1:
				up += 1
			else:
				down += 1
	widest = maxf(widest, float(maxi(up, down)) / values.size())
	if _way != 1 and float(up) / values.size() > _area:
		_way = 1
		changes.append(_tick)
	elif _way != -1 and float(down) / values.size() > _area:
		_way = -1
		changes.append(_tick)
	_tick += 1


## The most flashes, pairs of opposing changes, inside any one second.
func flashes_in_a_second() -> float:
	var most: int = 0
	for i: int in changes.size():
		var within: int = 0
		for j: int in range(i, changes.size()):
			if changes[j] < changes[i] + SECOND:
				within += 1
		most = maxi(most, within)
	return most / 2.0


func _turn(i: int, way: int, value: float) -> void:
	_going[i] = way
	_extreme[i] = value
	_when[i] = _tick
