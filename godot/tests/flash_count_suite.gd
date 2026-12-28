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
