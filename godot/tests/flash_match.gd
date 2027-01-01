# Counts flashing in a busy match, tick by tick: in the picture as shown, in the
# same picture without the effects, and in what the effects add to it. See
# flash_count.gd. Not a suite. Run Godot in a window with --resolution 768x432
# and pass: -- <ticks> [full|reduced] [fighters, such as itsuki,shihou] [1|2] [seed]
# The last is the match played: a limit holds when it holds for each of
# busy_match.gd's three seeds. Before it is how many frames are drawn for each
# tick, as a 60 or a 120 Hz screen does; the last of them is counted. Hair and
# cloth move a little differently between the two, so the higher figure is the
# one that must hold.
extends SceneTree

const Busy := preload("res://tests/busy_match.gd")
const FlashCount := preload("res://tests/flash_count.gd")
const Scene := preload("res://tests/flash_scene.gd")

## A change of relative luminance this large counts, as flash guidelines have it.
const CHANGE: float = 0.1
## The shares of the picture counted. The project's limit is at the smallest,
## a fortieth, as web guidance has it; the larger two tell how wide a change is.
const AREAS: Array[float] = [0.2, 0.05, 0.025]
const SIGNALS: Array[String] = ["as shown", "without effects", "added by effects"]
## Flashes a second at most, as drawn.
const LIMITS: Dictionary = {"full": 3.0, "reduced": 2.5}
## To show how near the limit a match lies it is counted again with this share of
## the area needed, and again with this share of the change in light needed.
const MARGIN: float = 0.92


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


func _grab(scene: Node) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return Scene.picture(self, scene.hud, scene.session.state)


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
		printerr("Usage: ... -- <ticks, more than 0> [full|reduced] [one,two] [1|2] [seed]")
		quit(1)
		return
	var frames: int = int(args[3]) if args.size() > 3 else 1
	if not frames in [1, 2]:
		printerr("Frames a tick: 1 or 2.")
		quit(1)
		return
	if not await FlashCount.steady(self):
		return
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	if args.size() > 2:
		scene.fighters.assign(args[2].split(","))
	root.add_child(scene)
	Scene.join(scene.hub_node.hub)
	# Straight into a fight that never ends, so that no round gets in the way.
	scene.session.state.phase = "fight"
	scene.session.rules.combat.endless = 1
	scene.set_physics_process(false)
	while scene.effects.warming:
		await process_frame
	scene.set_process(false)
	# Moved on by hand, so that both pictures of a tick show the same moment.
	var models: Array = [scene.view.model(0), scene.view.model(1)].filter(
			func(model: Node3D) -> bool: return model != null)
	for model: Node3D in models:
		model.set_process(false)
		model.call("reset")
	if args.has("reduced"):
		scene.effects.effects.set_reduced_flash(true)
	var seed_of_match: int = int(args[4]) if args.size() > 4 else Busy.SEEDS[0]
	var busy := Busy.new(seed_of_match)
	var meters: Array = []
	for area: float in AREAS:
		meters.append([FlashCount.new(area), FlashCount.new(area), FlashCount.new(area, INF)])
	var windows: Dictionary = FlashCount.windows()
	var smaller := FlashCount.new(AREAS[-1] * MARGIN)
	var smaller_windows: Dictionary = FlashCount.windows(FlashCount.CHANGE, MARGIN)
	var fainter := FlashCount.new(AREAS[-1])
	fainter.line = FlashCount.CHANGE * MARGIN
	var fainter_windows: Dictionary = FlashCount.windows(fainter.line)
	var most: float = 0.0
	var counts: Dictionary = {}
	for tick: int in ticks:
		scene.step(busy.words(scene.session.state))
		for kind: String in scene.effects.last_kinds:
			counts[kind] = counts.get(kind, 0) + 1
		# Each frame in the order the game draws it: the view, the effects, then the
		# camera's answer to a blow and the slam's dust.
		for frame: int in frames:
			scene.view.draw_between(scene._older, scene.session.state, float(frame + 1) / frames)
			scene.effects.frame(1.0 / (60.0 * frames), false, scene.session.state, scene.session.rules)
			scene.frame_stage(false)
			for model: Node3D in models:
				model.call("settle", 1.0 / (60.0 * frames))
			if frame < frames - 1:
				await process_frame
		var with: Image = await _grab(scene)
		scene.effects.effects.visible = false
		scene.effects.effects.screen.visible = false
		var without: Image = await _grab(scene)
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
		smaller.add(shown)
		FlashCount.add_to(smaller_windows, shown)
		fainter.add(shown)
		FlashCount.add_to(fainter_windows, shown)
	print("ticks %d, seed %d, frames drawn per tick %d, reduced flash %s, events %s" % [ticks,
			seed_of_match, frames, args.has("reduced"), counts])
	print("largest share of the picture the effects changed %.1f%%" % (most * 100.0))
	for n: int in AREAS.size():
		for i: int in SIGNALS.size():
			var meter: RefCounted = meters[n][i]
			print("over %.1f%% of the picture, %s: %d opposing changes, most flashes in a second %.1f, widest change %.1f%%, next %.2f%%" % [
					AREAS[n] * 100.0, SIGNALS[i], meter.changes.size(), meter.flashes_in_a_second(),
					meter.widest * 100.0, meter.nearest() * 100.0])
	print("inside any one window of %s, as shown: most flashes in a second %.1f" % [FlashCount.WINDOW,
			FlashCount.in_a_window(windows)])
	var worst: Dictionary = FlashCount.worst_window(windows)
	print("worst window at %s, ticks %s; whole picture at %.1f%%, ticks %s" % [worst.at, worst.ticks,
			AREAS[-1] * 100.0, FlashCount.worst_second((meters[-1][0] as RefCounted).changes)])
	var limit: float = LIMITS["reduced" if args.has("reduced") else "full"]
	print("windows at %.1f or over: %d, at %.1f or over: %d, of %d" % [limit,
			FlashCount.at_or_over(windows, limit), limit - 0.5, FlashCount.at_or_over(windows, limit - 0.5),
			(windows.each as Array).size()])
	for margin: Array in [["%.0f percent of the area needed" % (MARGIN * 100.0), smaller, smaller_windows],
			["a change counted from %.3f" % fainter.line, fainter, fainter_windows]]:
		print("with %s: whole picture %.1f, worst window %.1f, windows at %.1f or over: %d" % [margin[0],
				margin[1].flashes_in_a_second(), FlashCount.in_a_window(margin[2]), limit,
				FlashCount.at_or_over(margin[2], limit)])
	quit(1 if Scene.unseen else 0)
