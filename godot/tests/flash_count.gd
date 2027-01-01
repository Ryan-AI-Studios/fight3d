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
## A second figure beside the whole picture's, held to the same limit: the most
## inside any one window as large as ten degrees of sight on a 27-inch 1080p
## screen at 60 cm, where a quarter of that window is this share of the picture.
const WINDOW := Vector2i(17, 13)
const WINDOW_SHARE: float = 0.0102
## Picture points from one window to the next.
const WINDOW_STEP: int = 1

## The change that counts. Lowered to show a margin.
var line: float = CHANGE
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
## Shares that stayed under the area: [tick, way, share]. One whose change is
## counted a moment later was only its beginning.
var _near: Array[Array] = []


## area is the share of the picture that must change. A signal that is not a
## luminance, such as what effects add to it, takes bright INF.
func _init(area: float, bright: float = BRIGHT) -> void:
	_area = area
	_bright = bright


## True if every frame is a sixtieth, as --fixed-fps 60 makes it. Otherwise what
## goes by the clock differs from run to run, and so does the count: says so and
## ends the run. Every counting tool starts here, so here the log is told what
## lies over the fight in its pictures, as flash_scene.gd's join() sets it.
static func steady(tree: SceneTree) -> bool:
	# With vsync on, a 60 Hz screen would pass for the flag.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i: int in 4:
		await tree.process_frame
		if not is_equal_approx(tree.root.get_process_delta_time(), 1.0 / SECOND):
			printerr("Run Godot with --fixed-fps 60 (before --): counts differ between runs without it.")
			tree.quit(1)
			return false
	print("HUD: bars, names, clock, round text and key line are in every picture counted, both players joined")
	return true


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


## The windows, to be given each picture by add_to. Whether a pixel turned is
## the same in every window, so that is worked out once, in "pixels", and each
## window keeps only its own changes: thousands of counters would take minutes
## where this takes seconds.
static func windows(changed: float = CHANGE, area: float = 1.0) -> Dictionary:
	var each: Array = []
	for y: int in range(0, SMALL.y - WINDOW.y + 1, WINDOW_STEP):
		for x: int in range(0, SMALL.x - WINDOW.x + 1, WINDOW_STEP):
			each.append({"at": Vector2i(x, y), "way": 0, "changes": PackedInt32Array()})
	var counter: GDScript = load("res://tests/flash_count.gd")
	# No area is large enough for it: it only follows the pixels.
	var pixels: RefCounted = counter.new(INF)
	pixels.line = changed
	return {"pixels": pixels, "each": each, "area": area}


## Counts one more picture in every window, as add does for the whole picture.
static func add_to(all: Dictionary, values: PackedFloat32Array) -> void:
	var pixels: RefCounted = all.pixels
	pixels.add(values)
	var tick: int = pixels._tick - 1
	if tick == 0:
		return
	var going: PackedInt32Array = pixels._going
	var when: PackedInt32Array = pixels._when
	# How many turned lately, each way, above and left of every corner.
	var across: int = SMALL.x + 1
	var up := PackedInt32Array()
	var down := PackedInt32Array()
	up.resize(across * (SMALL.y + 1))
	down.resize(up.size())
	for y: int in SMALL.y:
		var row_up: int = 0
		var row_down: int = 0
		for x: int in SMALL.x:
			var i: int = y * SMALL.x + x
			if going[i] != 0 and tick - when[i] < TOGETHER:
				if going[i] == 1:
					row_up += 1
				else:
					row_down += 1
			var here: int = (y + 1) * across + x + 1
			up[here] = up[here - across] + row_up
			down[here] = down[here - across] + row_down
	var size: int = WINDOW.x * WINDOW.y
	var share: float = WINDOW_SHARE * SMALL.x * SMALL.y / size * float(all.area)
	for one: Dictionary in all.each:
		var at: Vector2i = one.at
		var top: int = at.y * across
		var bottom: int = (at.y + WINDOW.y) * across
		for way: int in [1, -1]:
			if one.way == way:
				continue
			var sums: PackedInt32Array = up if way == 1 else down
			# No more can be part of a new change than turned lately at all.
			var lately: int = sums[bottom + at.x + WINDOW.x] - sums[bottom + at.x] \
					- sums[top + at.x + WINDOW.x] + sums[top + at.x]
			if float(lately) / size <= share:
				continue
			if float(_new(going, when, at, way, tick, one.changes)) / size > share:
				one.way = way
				one.changes.append(tick)
				break


# The pixels of a window that turned this way lately and are no part of a change
# already counted there. A count takes what had gone its way and what turned on
# its own tick; with counts both ways behind it, only what turned since the last.
static func _new(going: PackedInt32Array, when: PackedInt32Array, at: Vector2i, way: int,
		tick: int, counted: PackedInt32Array) -> int:
	var last: int = -1 if counted.is_empty() else counted[-1]
	var since: bool = counted.size() > 1
	var found: int = 0
	for y: int in range(at.y, at.y + WINDOW.y):
		for i: int in range(y * SMALL.x + at.x, y * SMALL.x + at.x + WINDOW.x):
			if going[i] == way and tick - when[i] < TOGETHER \
					and (when[i] > last if since else when[i] != last):
				found += 1
	return found


## The most flashes in a second in any one window.
static func in_a_window(all: Dictionary) -> float:
	var most: float = 0.0
	for one: Dictionary in all.each:
		most = maxf(most, most_in_a_second(one.changes))
	return most


## How many windows have that many flashes in some second, or more.
static func at_or_over(all: Dictionary, figure: float) -> int:
	return (all.each as Array).filter(func(one: Dictionary) -> bool:
			return most_in_a_second(one.changes) >= figure).size()


## Where the window with the most flashes in a second lies, and the ticks of the
## changes in its worst second.
static func worst_window(all: Dictionary) -> Dictionary:
	var best: Dictionary = all.each[0]
	for one: Dictionary in all.each:
		if most_in_a_second(one.changes) > most_in_a_second(best.changes):
			best = one
	return {"at": best.at, "ticks": worst_second(best.changes)}


## The ticks of the changes in the second that holds the most of them.
static func worst_second(ticks: PackedInt32Array) -> Array:
	var most: Array = []
	for start: int in ticks:
		var within: Array = Array(ticks).filter(
				func(tick: int) -> bool: return tick >= start and tick < start + SECOND)
		if within.size() > most.size():
			most = within
	return most


## The most pairs of opposing changes inside any one second, of the ticks of them.
static func most_in_a_second(ticks: PackedInt32Array) -> float:
	var most: int = 0
	for i: int in ticks.size():
		var within: int = 0
		for j: int in range(i, ticks.size()):
			if ticks[j] < ticks[i] + SECOND:
				within += 1
		most = maxi(most, within)
	return most / 2.0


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
		if value - from >= line and way != 1 and from < _bright:
			_turn(i, 1, value)
		elif high - value >= line and way != -1 and value < _bright:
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
	for side: Array in [[1, rising], [-1, falling]]:
		var share: float = float(side[1]) / values.size()
		if _way != side[0] and share > 0.0 and share <= _area:
			_near.append([_tick, side[0], share])
	_tick += 1


## The most flashes, pairs of opposing changes, inside any one second.
func flashes_in_a_second() -> float:
	return most_in_a_second(changes)


## The largest share of the picture that came near a change and was not counted:
## close under the area, the count may be one more in another run of the game.
func nearest() -> float:
	var most: float = 0.0
	for near: Array in _near:
		most = maxf(most, near[2])
	return most


func _count(way: int) -> void:
	_way = way
	changes.append(_tick)
	_near = _near.filter(func(near: Array) -> bool:
			return near[1] != way or _tick - int(near[0]) >= TOGETHER)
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
