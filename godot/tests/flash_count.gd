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
## The size a picture is counted at. A window of 768x432 halves onto it exactly.
const SMALL := Vector2i(96, 54)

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
## Until a pixel first changes, how dark and how bright it has been.
var _high := PackedFloat32Array()
## Pixels whose last change is not yet part of one that was counted.
var _pending := PackedByteArray()


## area is the share of the picture that must change. A signal that is not a
## luminance, such as what effects add to it, takes bright INF.
func _init(area: float, bright: float = BRIGHT) -> void:
	_area = area
	_bright = bright


## The relative luminance of each pixel of the picture brought down to SMALL,
## every pixel of the picture counted: the light is averaged, block by block.
static func luminances(image: Image) -> PackedFloat32Array:
	var small: Image = image.duplicate()
	small.convert(Image.FORMAT_RGB8)
	small.srgb_to_linear()
	while small.get_width() >= SMALL.x * 2:
		small.shrink_x2()
	# Less than twice too large, so no pixel is passed over.
	if small.get_size() != SMALL:
		small.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_BILINEAR)
	var bytes: PackedByteArray = small.get_data()
	var values := PackedFloat32Array()
	values.resize(SMALL.x * SMALL.y)
	for i: int in values.size():
		values[i] = (0.2126 * bytes[i * 3] + 0.7152 * bytes[i * 3 + 1] + 0.0722 * bytes[i * 3 + 2]) / 255.0
	return values


func add(values: PackedFloat32Array) -> void:
	if _extreme.is_empty():
		# _extreme is the darkest until the pixel has a way to go.
		_extreme = values.duplicate()
		_high = values.duplicate()
		_going.resize(values.size())
		_when.resize(values.size())
		_pending.resize(values.size())
		_tick += 1
		return
	var up: int = 0
	var down: int = 0
	var rising: int = 0
	var falling: int = 0
	for i: int in values.size():
		var value: float = values[i]
		var from: float = _extreme[i]
		var way: int = _going[i]
		var high: float = _high[i] if way == 0 else from
		if value - from >= CHANGE and way != 1 and from < _bright:
			_turn(i, 1, value)
		elif high - value >= CHANGE and way != -1 and value < _bright:
			_turn(i, -1, value)
		elif way == 0:
			_extreme[i] = minf(from, value)
			_high[i] = maxf(high, value)
		elif (way == 1 and value > from) or (way == -1 and value < from):
			_extreme[i] = value
		# One going the way last counted is part of that change.
		if _going[i] == _way:
			_pending[i] = 0
		if _going[i] != 0 and _tick - _when[i] < TOGETHER:
			if _going[i] == 1:
				up += 1
				rising += _pending[i]
			else:
				down += 1
				falling += _pending[i]
	widest = maxf(widest, float(maxi(up, down)) / values.size())
	if _way != 1 and float(rising) / values.size() > _area:
		_count(1)
	elif _way != -1 and float(falling) / values.size() > _area:
		_count(-1)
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


func _count(way: int) -> void:
	_way = way
	changes.append(_tick)
	for i: int in _going.size():
		# Also one that went the other way on this very tick: an area that
		# changed places with this one, which is no change back.
		if _going[i] == way or _when[i] == _tick:
			_pending[i] = 0


func _turn(i: int, way: int, value: float) -> void:
	_going[i] = way
	_extreme[i] = value
	_when[i] = _tick
	_pending[i] = 1
