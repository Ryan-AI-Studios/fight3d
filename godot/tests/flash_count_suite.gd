# The flash count itself: strobing is counted change by change, also when the
# picture never gets back to where it began.
extends RefCounted

const FlashCount := preload("res://tests/flash_count.gd")

const PIXELS: int = 100


func run(t: RefCounted) -> void:
	t.equal(_count([0.15, 0.6], PIXELS, 1).flashes_in_a_second(), 30.0,
			"a strobe that stays bright of the plain picture counts every change")
	t.equal(_count([0.15, -0.15], PIXELS, 1).flashes_in_a_second(), 30.0,
			"and one that swings either side of it")
	t.equal(_count([0.0, 0.5], PIXELS, 15).flashes_in_a_second(), 2.0, "two flashes a second are two")
	var once: RefCounted = FlashCount.new(0.2)
	for value: float in [0.0, 0.5, 0.55, 0.6, 0.5, 0.52]:
		once.add(_picture(value, PIXELS))
	t.equal(once.changes.size(), 2, "a rise and a fall are two changes, the ripple after them none")
	t.equal(_count([0.0, 0.09], PIXELS, 1).changes.size(), 0, "less than a tenth is no change")
	t.equal(_count([0.0, 0.5], 20, 1).changes.size(), 0, "a fifth of the picture is not over a fifth")
	t.equal(_count([0.85, 1.0], PIXELS, 1).changes.size(), 0, "nor do two bright pictures count")

	_nearest(t)
	_around_the_start(t)
	_still(t)
	_swapped(t)
	_shrunk(t)
	_windowed(t)


# What stays just under the area is told, what grows into a change is not.
func _nearest(t: RefCounted) -> void:
	var near: RefCounted = FlashCount.new(0.2)
	near.add(_picture(0.0, PIXELS))
	near.add(_picture(0.5, 19))
	t.equal([near.changes.size(), near.nearest()], [0, 0.19], "nineteen of a hundred is next")
	var grown: RefCounted = FlashCount.new(0.2)
	for pixels: int in [0, 15, 40]:
		grown.add(_picture(0.5, pixels))
	t.equal([grown.changes.size(), grown.nearest()], [1, 0.0], "a change's own beginning is not")


# Swings a tenth or more wide that stay within a tenth of the first picture.
func _around_the_start(t: RefCounted) -> void:
	for case: Array in [[0.5, [0.41, 0.55]], [0.0, [0.08, -0.08]]]:
		var flashes: RefCounted = FlashCount.new(0.2)
		flashes.add(_picture(case[0], PIXELS))
		for tick: int in 120:
			flashes.add(_picture(case[1][tick % 2], PIXELS))
		t.equal(flashes.flashes_in_a_second(), 30.0, "a strobe around its starting value %.1f counts" % case[0])


# Two real changes, then the same picture: no more changes.
func _still(t: RefCounted) -> void:
	var picture: PackedFloat32Array = _picture(0.5, PIXELS)
	for i: int in 30:
		picture[i] = 0.0
	var flashes: RefCounted = FlashCount.new(0.2)
	flashes.add(picture)
	for i: int in 30:
		picture[i] = 0.5
	flashes.add(picture)
	for i: int in range(30, 60):
		picture[i] = 0.0
	for tick: int in 5:
		flashes.add(picture)
	t.equal(flashes.changes, PackedInt32Array([1, 2]), "a still picture counts no changes")


# Two areas changing places once is one change, not a flash.
func _swapped(t: RefCounted) -> void:
	var picture: PackedFloat32Array = _picture(0.2, PIXELS)
	for i: int in 30:
		picture[i] = 0.0
		picture[30 + i] = 0.5
	var flashes: RefCounted = FlashCount.new(0.2)
	flashes.add(picture)
	for i: int in 30:
		picture[i] = 0.5
		picture[30 + i] = 0.0
	for tick: int in 5:
		flashes.add(picture)
	t.equal(flashes.changes.size(), 1, "a swap of two areas is one change")


# A shrunk picture keeps the light of every pixel, also of a line one pixel wide.
func _shrunk(t: RefCounted) -> void:
	var picture: Image = Image.create_empty(FlashCount.SMALL.x * 8, FlashCount.SMALL.y * 8, false,
			Image.FORMAT_RGB8)
	for y: int in picture.get_height():
		for x: int in FlashCount.SMALL.x:
			picture.set_pixel(x * 8 + 1, y, Color.WHITE)
	var light: float = 0.0
	var values: PackedFloat32Array = FlashCount.luminances(picture)
	for value: float in values:
		light += value
	t.ok(absf(light / values.size() - 0.125) < 0.01,
			"an eighth of the pixels lit is an eighth of the light, not %.3f" % (light / values.size()))


# A patch too small for the whole picture's share is over a window's; the same
# light in two corners is in no window together.
func _windowed(t: RefCounted) -> void:
	var across: int = FlashCount.SMALL.x
	for case: Array in [[[Vector2i(40, 20)], 1.5], [[Vector2i(0, 0), Vector2i(88, 40)], 0.0]]:
		var whole: RefCounted = FlashCount.new(0.025)
		var all: Array = FlashCount.windows()
		for tick: int in 60:
			var picture := PackedFloat32Array()
			picture.resize(across * FlashCount.SMALL.y)
			for corner: Vector2i in case[0]:
				# Sixty pixels in all.
				for y: int in (10 if (case[0] as Array).size() == 1 else 5):
					for x: int in 6:
						picture[(corner.y + y) * across + corner.x + x] = 0.5 if (tick / 15) % 2 == 1 else 0.0
			whole.add(picture)
			FlashCount.add_to(all, picture)
		t.equal([whole.flashes_in_a_second(), FlashCount.in_a_window(all)], [0.0, case[1]],
				"%d patches: the whole picture and a window" % (case[0] as Array).size())


# Two seconds of the first count pixels alternating, hold ticks at each level.
func _count(levels: Array, pixels: int, hold: int) -> RefCounted:
	var flashes: RefCounted = FlashCount.new(0.2)
	for tick: int in 120:
		flashes.add(_picture(levels[(tick / hold) % 2], pixels))
	return flashes


func _picture(value: float, pixels: int) -> PackedFloat32Array:
	var picture := PackedFloat32Array()
	picture.resize(PIXELS)
	for i: int in pixels:
		picture[i] = value
	return picture
