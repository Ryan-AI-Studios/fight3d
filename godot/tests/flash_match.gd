# Counts large flashes in a busy match: each tick is drawn with and without the
# effects, and the share of the picture they brighten or darken is measured. Not
# a suite. Run Godot in a window with --resolution 960x540 and pass:
# -- <ticks> [reduced]
extends SceneTree

const Busy := preload("res://tests/busy_match.gd")

const SMALL := Vector2i(192, 108)
## A change of relative luminance this large counts, as flash guidelines have it.
const CHANGE: float = 0.1
const LARGE: float = 0.2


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


func _run(args: PackedStringArray) -> void:
	var ticks: int = int(args[0]) if args.size() > 0 else 1800
	await process_frame
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.effects.warming:
		await process_frame
	scene.set_process(false)
	if args.has("reduced"):
		scene.effects.effects.set_reduced_flash(true)
	var busy := Busy.new()
	var shares := PackedFloat32Array()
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
		shares.append(share(with, without))
	_report(shares, counts)
	quit(0)


func _report(shares: PackedFloat32Array, counts: Dictionary) -> void:
	# A flash begins when the share rises past the limit.
	var starts: PackedInt32Array = []
	var most: float = 0.0
	var over_five: int = 0
	var rises_five: PackedInt32Array = []
	for i: int in shares.size():
		most = maxf(most, shares[i])
		if shares[i] > LARGE and (i == 0 or shares[i - 1] <= LARGE):
			starts.append(i)
		if shares[i] > 0.05 and (i == 0 or shares[i - 1] <= 0.05):
			rises_five.append(i)
	over_five = rises_five.size()
	print("ticks %d, events %s" % [shares.size(), counts])
	print("largest share of the picture changed %.1f%%" % (most * 100.0))
	print("flashes over 20%%: %d, most in one second %d" % [starts.size(), _busiest(starts)])
	print("changes over 5%%: %d, most in one second %d" % [over_five, _busiest(rises_five)])


static func _busiest(starts: PackedInt32Array) -> int:
	var most: int = 0
	for start: int in starts:
		var within: int = 0
		for other: int in starts:
			within += 1 if other >= start and other < start + 60 else 0
		most = maxi(most, within)
	return most
