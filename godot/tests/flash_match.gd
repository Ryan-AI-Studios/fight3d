# Counts flashing in a busy match, tick by tick: in the picture as shown, in the
# same picture without the effects, and in what the effects add to it. See
# flash_count.gd. Not a suite. Run Godot in a window with --resolution 960x540
# and pass: -- <ticks> [reduced]
extends SceneTree

const Busy := preload("res://tests/busy_match.gd")
const FlashCount := preload("res://tests/flash_count.gd")

const SMALL := Vector2i(96, 54)
## A change of relative luminance this large counts, as flash guidelines have it.
const CHANGE: float = 0.1
## The share of the picture this project limits, and two smaller ones: the
## usual web guidance is about a fortieth of a screen.
const AREAS: Array[float] = [0.2, 0.05, 0.025]
const SIGNALS: Array[String] = ["as shown", "without effects", "added by effects"]


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


static func _luminance(color: Color) -> float:
	var linear: Color = color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	return image


## The share of the picture whose luminance differs between the two.
static func share(with: Image, without: Image) -> float:
	var small: Array[Image] = [with.duplicate(), without.duplicate()]
	for image: Image in small:
		image.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_BILINEAR)
	var changed: int = 0
	for y: int in SMALL.y:
		for x: int in SMALL.x:
			if absf(_luminance(small[0].get_pixel(x, y)) - _luminance(small[1].get_pixel(x, y))) >= CHANGE:
				changed += 1
	return float(changed) / (SMALL.x * SMALL.y)


static func _luminances(image: Image) -> PackedFloat32Array:
	var small: Image = image.duplicate()
	small.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_BILINEAR)
	var values := PackedFloat32Array()
	values.resize(SMALL.x * SMALL.y)
	for y: int in SMALL.y:
		for x: int in SMALL.x:
			values[y * SMALL.x + x] = _luminance(small.get_pixel(x, y))
	return values


func _run(args: PackedStringArray) -> void:
	var ticks: int = int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 0
	if ticks <= 0 or (args.size() > 1 and args[1] != "reduced"):
		printerr("Usage: ... -- <ticks, more than 0> [reduced]")
		quit(1)
		return
	await process_frame
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	# Straight into a fight that never ends, so that no round gets in the way.
	scene.session.state.phase = "fight"
	scene.session.rules.combat.endless = 1
	scene.set_physics_process(false)
	while scene.effects.warming:
		await process_frame
	scene.set_process(false)
	if args.has("reduced"):
		scene.effects.effects.set_reduced_flash(true)
	var busy := Busy.new()
	var meters: Array = []
	for area: float in AREAS:
		meters.append([FlashCount.new(area), FlashCount.new(area), FlashCount.new(area, INF)])
	var most: float = 0.0
	var counts: Dictionary = {}
	for tick: int in ticks:
		scene.step(busy.words(scene.session.state))
		for kind: String in scene.effects.last_kinds:
			counts[kind] = counts.get(kind, 0) + 1
		scene.view.draw_between(scene._older, scene.session.state, 1.0)
		scene.effects.frame(1.0 / 60.0, false, scene.session.state, scene.session.rules)
		scene.hud.visible = false
		var with: Image = await _grab()
		scene.effects.effects.visible = false
		scene.effects.effects.screen.visible = false
		var without: Image = await _grab()
		scene.effects.effects.visible = true
		scene.effects.effects.screen.visible = true
		most = maxf(most, share(with, without))
		var shown: PackedFloat32Array = _luminances(with)
		var plain: PackedFloat32Array = _luminances(without)
		var added := PackedFloat32Array()
		added.resize(shown.size())
		for i: int in shown.size():
			added[i] = shown[i] - plain[i]
		for row: Array in meters:
			row[0].add(shown)
			row[1].add(plain)
			row[2].add(added)
	print("ticks %d, reduced flash %s, events %s" % [ticks, args.has("reduced"), counts])
	print("largest share of the picture the effects changed %.1f%%" % (most * 100.0))
	for n: int in AREAS.size():
		for i: int in SIGNALS.size():
			var meter: RefCounted = meters[n][i]
			print("over %.1f%% of the picture, %s: %d opposing changes, most flashes in a second %.1f, widest change %.1f%%" % [
					AREAS[n] * 100.0, SIGNALS[i], meter.changes.size(), meter.flashes_in_a_second(),
					meter.widest * 100.0])
	quit(0)
