# Counts flashing in a busy match, tick by tick: in the picture as shown, in the
# same picture without the effects, and in what the effects add to it. See
# flash_count.gd. Not a suite. Run Godot in a window with --resolution 768x432
# and pass: -- <ticks> [reduced]
extends SceneTree

const Busy := preload("res://tests/busy_match.gd")
const FlashCount := preload("res://tests/flash_count.gd")

## A change of relative luminance this large counts, as flash guidelines have it.
const CHANGE: float = 0.1
## The shares of the picture counted. The project's limit is at the smallest,
## a fortieth, as web guidance has it; the larger two tell how wide a change is.
const AREAS: Array[float] = [0.2, 0.05, 0.025]
const SIGNALS: Array[String] = ["as shown", "without effects", "added by effects"]


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	return image


## The share of the picture whose luminance differs between the two.
static func share(with: PackedFloat32Array, without: PackedFloat32Array) -> float:
	var changed: int = 0
	for i: int in with.size():
		if absf(with[i] - without[i]) >= CHANGE:
			changed += 1
	return float(changed) / with.size()


func _run(args: PackedStringArray) -> void:
	var ticks: int = int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 0
	if ticks <= 0 or (args.size() > 1 and not args[1] in ["reduced", "full"]):
		printerr("Usage: ... -- <ticks, more than 0> [reduced]")
		quit(1)
		return
	if not await FlashCount.steady(self):
		return
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	if args.size() > 2:
		scene.fighters.assign(args[2].split(","))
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
	var windows: Array = FlashCount.windows()
	var most: float = 0.0
	var counts: Dictionary = {}
	for tick: int in ticks:
		scene.step(busy.words(scene.session.state))
		for kind: String in scene.effects.last_kinds:
			counts[kind] = counts.get(kind, 0) + 1
		scene.view.draw_between(scene._older, scene.session.state, 1.0)
		scene.effects.frame(1.0 / 60.0, false, scene.session.state, scene.session.rules)
		# The camera's answer to a blow and the slam's dust, as the game draws them.
		scene.frame_stage(false)
		scene.hud.visible = false
		var with: Image = await _grab()
		scene.effects.effects.visible = false
		scene.effects.effects.screen.visible = false
		var without: Image = await _grab()
		scene.effects.effects.visible = true
		scene.effects.effects.screen.visible = true
		var shown: PackedFloat32Array = FlashCount.luminances(with)
		var plain: PackedFloat32Array = FlashCount.luminances(without)
		most = maxf(most, share(shown, plain))
		var added := PackedFloat32Array()
		added.resize(shown.size())
		for i: int in shown.size():
			added[i] = shown[i] - plain[i]
		for row: Array in meters:
			row[0].add(shown)
			row[1].add(plain)
			row[2].add(added)
		FlashCount.add_to(windows, shown)
	print("ticks %d, reduced flash %s, events %s" % [ticks, args.has("reduced"), counts])
	print("largest share of the picture the effects changed %.1f%%" % (most * 100.0))
	for n: int in AREAS.size():
		for i: int in SIGNALS.size():
			var meter: RefCounted = meters[n][i]
			print("over %.1f%% of the picture, %s: %d opposing changes, most flashes in a second %.1f, widest change %.1f%%, next %.2f%%" % [
					AREAS[n] * 100.0, SIGNALS[i], meter.changes.size(), meter.flashes_in_a_second(),
					meter.widest * 100.0, meter.nearest() * 100.0])
	print("inside any one window of %s, as shown: most flashes in a second %.1f" % [FlashCount.WINDOW,
			FlashCount.in_a_window(windows)])
	quit(0)
