# Counts flashing around the Energy Attacks as flash_match.gd does, or times their
# frames. Not a suite. It needs a window:
#   --resolution 768x432 --fixed-fps 60 ... -- normal  (or reduced)
#   --resolution 1920x1080 ... -- perf
# A second word names the two fighters, such as shihou,itsuki, and a third one
# case to run alone, by the start of its name. A case that presses Ultimate
# fails the run unless its held scene played.
extends "res://tests/flash_scene.gd"

const FlashCount := preload("res://tests/flash_count.gd")
const E: int = InputWord.ENERGY
const U: int = InputWord.ULTIMATE
const R: int = InputWord.RIGHT
const L: int = InputWord.LEFT
const H: int = InputWord.HORIZONTAL
const AREAS: Array[float] = [0.2, 0.05, 0.025]

var _names: PackedStringArray = ["itsuki", "itsuki"]
var _missed: bool = false


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


func _run(args: PackedStringArray) -> void:
	var mode: String = args[0] if not args.is_empty() else ""
	_mode = mode
	if not mode in ["normal", "reduced", "perf"]:
		printerr("Usage: ... -- normal, reduced or perf")
		quit(1)
		return
	await process_frame
	if mode != "perf" and not await FlashCount.steady(self):
		return
	if mode == "perf":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if args.size() > 1:
		_names = args[1].split(",")
	for case: Array in [["beam", 4.0, R | E, 0, 130], ["wind", 4.0, E, 0, 80], ["clash", 5.0, R | E, L | E, 130],
			["ultimate", 1.8, U, 0, 450], ["ultimate far side", 1.8, 0, U, 450], ["drawn breath and trails", 1.6, L | E, R | E, 90], ["both trails", 1.4, H, H, 60],
			]:
		if args.size() > 2 and not str(case[0]).begins_with(args[2]):
			continue
		await _case(str(case[0]), float(case[1]), int(case[2]), int(case[3]), int(case[4]), mode)
	quit(1 if _missed or unseen else 0)


func _case(label: String, apart: float, one: int, two: int, ticks: int, mode: String) -> void:
	if _scene != null:
		_scene.queue_free()
		await process_frame
	await _open(_names[0], _names[1])
	_scene.session.state = _fresh()
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in 2:
		var fighter: Dictionary = _scene.session.state.fighters[i]
		fighter.x = roundi(apart * 5000.0) * (-1 if i == 0 else 1)
		fighter.energy = 300
	for i: int in 20:
		await _tick()
	var meters: Array = []
	for area: float in AREAS:
		meters.append([FlashCount.new(area), FlashCount.new(area), FlashCount.new(area, INF)])
	var times: PackedFloat32Array = []
	var gpu: PackedFloat32Array = []
	# Whose Ultimate's scene was held, or -1.
	var held: int = -1
	for tick: int in ticks:
		var started: int = Time.get_ticks_usec()
		await _tick([one if tick == 0 else 0, two if tick == 0 else 0])
		var scene_by: Array = _scene.session.state.scene_by
		if int(_scene.session.state.scene_left) > 0:
			held = 0 if int(scene_by[0]) != 0 else 1
		if mode == "perf":
			await RenderingServer.frame_post_draw
			times.append((Time.get_ticks_usec() - started) / 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		else:
			await RenderingServer.frame_post_draw
			var values: PackedFloat32Array = FlashCount.luminances(picture(self, _scene.hud, _scene.session.state))
			var effects: Node3D = _scene.effects.effects
			effects.visible = false
			effects.screen.visible = false
			await process_frame
			await RenderingServer.frame_post_draw
			var plain: PackedFloat32Array = FlashCount.luminances(picture(self, _scene.hud, _scene.session.state))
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
	if (one | two) & U != 0:
		_landed(label, held)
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
			print("%s | %s | over %.1f%% | %s: %d changes, %.1f flashes/s, widest %.1f%%, next %.2f%%, at %s" % [mode, label,
					AREAS[n] * 100.0, signals[k], meter.changes.size(), meter.flashes_in_a_second(),
					meter.widest * 100.0, meter.nearest() * 100.0, meter.changes])


func _landed(label: String, by: int) -> void:
	if by < 0:
		_missed = true
		printerr("MISSED %s never lands" % label)
		return
	var moves: Dictionary = _scene.session.rules.fighters[_scene.session.state.fighters[by].who].moves
	for name: String in moves:
		if int(moves[name].get("scene", 0)) > 0:
			print("LANDED %s | %s by player %d" % [label, name, by + 1])
