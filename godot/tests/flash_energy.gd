# Counts flashing around the Energy Attacks as flash_match.gd does, or times their
# frames. Not a suite. It needs a window:
#   --resolution 768x432 ... -- normal  (or reduced)
#   --resolution 1920x1080 ... -- perf
# A second word names the two fighters, such as shihou,itsuki, and a third one
# case to run alone.
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")
const FlashCount := preload("res://tests/flash_count.gd")
const E: int = InputWord.ENERGY
const U: int = InputWord.ULTIMATE
const R: int = InputWord.RIGHT
const L: int = InputWord.LEFT
const H: int = InputWord.HORIZONTAL
const AREAS: Array[float] = [0.2, 0.05, 0.025]

var _scene: Node


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


func _run(args: PackedStringArray) -> void:
	var mode: String = args[0] if not args.is_empty() else ""
	if not mode in ["normal", "reduced", "perf"]:
		printerr("Usage: ... -- normal, reduced or perf")
		quit(1)
		return
	await process_frame
	if mode == "perf":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	if args.size() > 1:
		_scene.fighters.assign(args[1].split(","))
	root.add_child(_scene)
	_scene.session.state.phase = "fight"
	_scene.session.rules.combat.endless = 1
	_scene.set_physics_process(false)
	while _scene.effects.warming:
		await process_frame
	_scene.set_process(false)
	if mode == "reduced":
		_scene.effects.effects.set_reduced_flash(true)
	for case: Array in [["beam", 4.0, R | E, 0, 130], ["wind", 4.0, E, 0, 80], ["clash", 5.0, R | E, L | E, 130],
			["ultimate", 1.8, U, 0, 450], ["ultimate far side", 1.8, 0, U, 450], ["drawn breath and trails", 1.6, L | E, R | E, 90], ["both trails", 1.4, H, H, 60],
			]:
		if args.size() > 2 and str(case[0]) != args[2]:
			continue
		await _case(str(case[0]), float(case[1]), int(case[2]), int(case[3]), int(case[4]), mode)
	quit(0)


func _case(label: String, apart: float, one: int, two: int, ticks: int, mode: String) -> void:
	var Match := load("res://sim/match.gd")
	_scene.clear_show() if _scene.has_method("clear_show") else _scene.effects.clear()
	_scene.session.state = Match.new_state(_scene.session.rules)
	_scene.session.state.phase = "fight"
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in 2:
		var fighter: Dictionary = _scene.session.state.fighters[i]
		fighter.x = roundi(apart * 5000.0) * (-1 if i == 0 else 1)
		fighter.energy = 300
	for i: int in 20:
		await _frame(0, 0)
	var meters: Array = []
	for area: float in AREAS:
		meters.append([FlashCount.new(area), FlashCount.new(area), FlashCount.new(area, INF)])
	var times: PackedFloat32Array = []
	var gpu: PackedFloat32Array = []
	for tick: int in ticks:
		var started: int = Time.get_ticks_usec()
		await _frame(one if tick == 0 else 0, two if tick == 0 else 0)
		if mode == "perf":
			await RenderingServer.frame_post_draw
			times.append((Time.get_ticks_usec() - started) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		else:
			await RenderingServer.frame_post_draw
			var values: PackedFloat32Array = FlashCount.luminances(root.get_texture().get_image())
			var effects: Node3D = _scene.effects.effects
			effects.visible = false
			effects.screen.visible = false
			await process_frame
			await RenderingServer.frame_post_draw
			var plain: PackedFloat32Array = FlashCount.luminances(root.get_texture().get_image())
			effects.visible = true
			effects.screen.visible = true
			var added := PackedFloat32Array()
			added.resize(values.size())
			for i: int in values.size():
				added[i] = values[i] - plain[i]
			for row: Array in meters:
				row[0].add(values)
				row[1].add(plain)
				row[2].add(added)
	if mode == "perf":
		times.sort()
		gpu.sort()
		print("%s: frame ms median %.2f, 99th %.2f, worst %.2f; gpu ms median %.2f, worst %.2f" % [label,
				times[times.size() / 2], times[int(times.size() * 0.99)], times[-1],
				gpu[gpu.size() / 2], gpu[-1]])
		return
	var signals: Array = ["as shown", "without effects", "added by effects"]
	for n: int in AREAS.size():
		for k: int in 3:
			var meter: RefCounted = meters[n][k]
			print("%s | %s | over %.1f%% | %s: %d changes, %.1f flashes/s, widest %.1f%%, at %s" % [mode, label,
					AREAS[n] * 100.0, signals[k], meter.changes.size(), meter.flashes_in_a_second(),
					meter.widest * 100.0, meter.changes])


func _frame(one: int, two: int) -> void:
	_scene.step([one, two])
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)
	_scene.hud.visible = false
	await process_frame
