# The flash count itself: strobing is counted change by change, also when the
# picture never gets back to where it began.
extends RefCounted

const FlashCount := preload("res://tests/flash_count.gd")
const Scene := preload("res://tests/flash_scene.gd")
const Blows := preload("res://tests/flash_blows.gd")
const Loader := preload("res://data/loader.gd")
const Hub := preload("res://input/hub.gd")
const Ultimate := preload("res://sim/ultimate.gd")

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
	_alike(t)
	_margin(t)
	_own_moves(t)
	_hud_left_in(t)
	_joined(t)
	_smaller_area(t)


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
		var all: Dictionary = FlashCount.windows()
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


# Each window counts what a counter given only its own part of the picture
# would: patches that brighten and darken at their own paces, over one another.
func _alike(t: RefCounted) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var across: int = FlashCount.SMALL.x
	var window: Vector2i = FlashCount.WINDOW
	var all: Dictionary = FlashCount.windows()
	var picked: Array = []
	for i: int in range(0, (all.each as Array).size(), 101):
		var share: float = FlashCount.WINDOW_SHARE * across * FlashCount.SMALL.y / (window.x * window.y)
		picked.append([all.each[i], FlashCount.new(share)])
	var patches: Array = []
	for i: int in 40:
		patches.append([random.randi_range(0, across - 12), random.randi_range(0, FlashCount.SMALL.y - 12),
				random.randi_range(3, 12), random.randi_range(3, 12), random.randi_range(2, 25)])
	for tick: int in 180:
		var picture := PackedFloat32Array()
		picture.resize(across * FlashCount.SMALL.y)
		picture.fill(0.3)
		for patch: Array in patches:
			var level: float = [0.15, 0.3, 0.45, 0.9][(tick / int(patch[4]) + int(patch[0])) % 4]
			for y: int in range(patch[1], patch[1] + patch[3]):
				for x: int in range(patch[0], patch[0] + patch[2]):
					picture[y * across + x] = level
		FlashCount.add_to(all, picture)
		for one: Array in picked:
			var at: Vector2i = one[0].at
			var part := PackedFloat32Array()
			for y: int in range(at.y, at.y + window.y):
				part.append_array(picture.slice(y * across + at.x, y * across + at.x + window.x))
			one[1].add(part)
	var wrong: int = 0
	var counted: int = 0
	for one: Array in picked:
		counted += (one[1].changes as PackedInt32Array).size()
		if one[0].changes != one[1].changes:
			wrong += 1
	t.ok(counted > 100, "there is something to count: %d changes" % counted)
	t.equal(wrong, 0, "windows that count otherwise than a counter of their own part")


# A change a little under the line counts only with the line lowered, and the
# windows at or over a figure are told apart by it.
func _margin(t: RefCounted) -> void:
	var as_is: Dictionary = FlashCount.windows()
	var lowered: Dictionary = FlashCount.windows(FlashCount.CHANGE * 0.92)
	for tick: int in 60:
		var picture := PackedFloat32Array()
		picture.resize(FlashCount.SMALL.x * FlashCount.SMALL.y)
		for y: int in range(20, 30):
			for x: int in range(40, 46):
				picture[y * FlashCount.SMALL.x + x] = 0.095 if (tick / 10) % 2 == 1 else 0.0
		FlashCount.add_to(as_is, picture)
		FlashCount.add_to(lowered, picture)
	t.equal([FlashCount.in_a_window(as_is), FlashCount.at_or_over(as_is, 0.5)], [0.0, 0],
			"0.095 is no change")
	var most: float = FlashCount.in_a_window(lowered)
	var count: int = FlashCount.at_or_over(lowered, most)
	t.ok(most == 2.5 and count > 0 and count < (lowered.each as Array).size()
			and FlashCount.at_or_over(lowered, most + 0.5) == 0,
			"with the line lower it is %.1f a second, in %d windows" % [most, count])


# 92 percent of a window's 52.9 pixels is 48.7: fifty count only with that.
func _smaller_area(t: RefCounted) -> void:
	var as_is: Dictionary = FlashCount.windows()
	var smaller: Dictionary = FlashCount.windows(FlashCount.CHANGE, 0.92)
	for tick: int in 60:
		var picture := PackedFloat32Array()
		picture.resize(FlashCount.SMALL.x * FlashCount.SMALL.y)
		for y: int in range(20, 30):
			for x: int in range(40, 45):
				picture[y * FlashCount.SMALL.x + x] = 0.5 if (tick / 10) % 2 == 1 else 0.0
		FlashCount.add_to(as_is, picture)
		FlashCount.add_to(smaller, picture)
	t.equal([FlashCount.in_a_window(as_is), FlashCount.in_a_window(smaller)], [0.0, 2.5],
			"fifty pixels, as they are and with 92 percent of the area needed")


# Once both are joined no seat is empty, so nothing asks a player to join.
func _joined(t: RefCounted) -> void:
	var hub := Hub.new()
	Scene.join(hub)
	t.ok(not hub.router.devices.has(hub.router.NONE), "both seats are taken: %s" % [hub.router.devices])


# The slow move to be countered in is the opponent's own, in a mirror too.
func _own_moves(t: RefCounted) -> void:
	var book: Dictionary = {"Quick": {"kind": "vertical", "start": 8}, "Slow": {"kind": "vertical", "start": 20},
			"Bolt": {"kind": "beam", "start": 30}}
	t.equal(Scene._candidates(book, "Another's"), ["Slow"], "a move he does not have is not asked for")
	t.equal(Scene._candidates(book, "Quick"), ["Quick", "Slow"], "his slow cut comes first")
	var rules: Dictionary = Loader.load_rules(["itsuki", "shihou"]).rules
	for i: int in 2:
		var name: String = ["itsuki", "shihou"][i]
		t.ok(rules.fighters[i].moves.has(Blows.SLOW[name]), "%s has his slow cut" % name)


# A player sees the health bars and the text: every counting tool takes its
# pictures through flash_scene.gd, which fails a run whose HUD is not seen.
func _hud_left_in(t: RefCounted) -> void:
	var own: Array = []
	var read: int = 0
	for file: String in DirAccess.get_files_at("res://tests"):
		if file.begins_with("flash_") and file.ends_with(".gd") and not file.ends_with("_suite.gd") \
				and file != "flash_scene.gd":
			read += 1
			if FileAccess.get_file_as_string("res://tests/" + file).contains("get_image()"):
				own.append(file)
	t.ok(read >= 5 and own.is_empty(), "no tool takes a picture of its own: %s of %d" % [own, read])
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var hud: CanvasLayer = scene.hud
	t.ok(Scene.hud_seen(hud), "the HUD of a built match is seen")
	for part: Variant in [hud, hud._fills[0], hud._fills[0].get_parent(), hud._clock]:
		part.hide()
		t.ok(not Scene.hud_seen(hud), "and not with %s hidden" % part.get_class())
		part.show()
	# The Final Stroke's scene hides it by the game's own rule: no fault there.
	var state: Dictionary = scene.session.state.duplicate(true)
	hud.hide()
	state.scene_left = 1
	state.scene_by = [Ultimate.FINAL, 0]
	t.ok(not Scene.hud_missing(hud, state), "no fault in the Final Stroke's scene")
	t.ok(Scene.hud_missing(hud, scene.session.state), "a fault outside it")
	scene.queue_free()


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
