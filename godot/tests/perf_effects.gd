# Times the effects lab at 1080p with vertical sync off. Not a suite. Run Godot
# in a window with --resolution 1920x1080 --disable-vsync, and pass:
# -- <seconds per case> [offscreen|onscreen note]
extends SceneTree

const Lab := preload("res://view/effects/effects_lab.gd")
const LabActions := preload("res://view/effects/lab_actions.gd")

var _lab: Lab


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and not (args[0].is_valid_float() and float(args[0]) > 0.0):
		printerr("The seconds per case must be a number above zero, got '%s'" % args[0])
		quit(1)
		return
	_run(args)


func _run(args: PackedStringArray) -> void:
	var seconds: float = float(args[0]) if args.size() > 0 else 4.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_lab = (load("res://view/effects/effects_lab.tscn") as PackedScene).instantiate() as Lab
	_lab.automatic = false
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	# Resizing can pull the window back on screen; keep it out of the owner's way.
	DisplayServer.window_set_position(Vector2i(-4000, -4000) if not args.has("onscreen") else Vector2i.ZERO)
	root.add_child(_lab)
	current_scene = _lab
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	while not _lab.warmed:
		await process_frame
	for i: int in 30:
		await process_frame
	print("adapter %s, viewport %s, window at %s" % [RenderingServer.get_video_adapter_name(), root.size,
			DisplayServer.window_get_position()])
	# The first use of each effect after warm-up: a stutter would show here.
	var first: PackedStringArray = []
	for action: String in LabActions.EVERYTHING:
		_lab.clear()
		var times: PackedFloat32Array = (await _measure(0.8, action, 10.0)).times
		first.append("%s %.1f" % [action, _sorted(times)[-1]])
	print("worst frame on first use, ms: " + ", ".join(first))
	for level: int in 3:
		_lab.set_quality(level)
		for case_name: String in ["idle", "worst"]:
			_lab.clear()
			await _measure(0.5, "", 10.0)
			# The worst moment repeats so that most samples have effects on screen.
			var run: Dictionary = await _measure(seconds, "" if case_name == "idle" else "worst", 1.4)
			var gpu: float = run.gpu
			var sorted: PackedFloat32Array = _sorted(run.times)
			var total: float = 0.0
			for time: float in sorted:
				total += time
			print("%s %s: %d frames, average %.2f ms, 95th %.2f ms, 99th %.2f ms, worst %.2f ms, render GPU avg %.2f ms" % [
					["low", "medium", "high"][level], case_name, sorted.size(), total / sorted.size(),
					sorted[int(sorted.size() * 0.95)], sorted[int(sorted.size() * 0.99)], sorted[-1], gpu])
	print("Timing done")
	quit(0)


func _sorted(times: PackedFloat32Array) -> PackedFloat32Array:
	var copy: PackedFloat32Array = times.duplicate()
	copy.sort()
	return copy


## Runs the scene in real time and returns "times", every frame in ms, and
## "gpu", the average GPU render time.
func _measure(seconds: float, action: String, repeat: float) -> Dictionary:
	var times := PackedFloat32Array()
	var gpu: float = 0.0
	var spent: float = 0.0
	var next: float = 0.0
	var before: int = Time.get_ticks_usec()
	while spent < seconds:
		if action != "" and spent >= next:
			# After a stall the missed runs are dropped, not fired at once.
			while next <= spent:
				next += repeat
			_lab.actions.run(action)
		await process_frame
		var now: int = Time.get_ticks_usec()
		var delta: float = float(now - before) / 1000000.0
		before = now
		spent += delta
		_lab.step(minf(delta, 0.05))
		times.append(delta * 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	return {"times": times, "gpu": gpu / maxi(times.size(), 1)}
