# Times a real busy match with and without the effects at each quality, with
# vertical sync off. Not a suite. Run Godot in a window with --resolution
# 1920x1080 --disable-vsync, and pass: -- <seconds per case> [shihou,itsuki]
# With COPY in the environment the first fighter's stone copy is kept standing,
# for one who has it.
extends SceneTree

const Busy := preload("res://tests/busy_match.gd")

var _scene: Node
var _busy := Busy.new()
var _words: Array = [0, 0]


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


# The match asks for player 1 first, once each tick.
func _word(player: int) -> int:
	if player == 0:
		_words = _busy.words(_scene.session.state)
		if OS.has_environment("COPY"):
			_keep_copy(_scene.session.state.fighters[0])
	return _words[player]


# A metre ahead of him, where his hop back would leave it, whenever it has gone.
func _keep_copy(fighter: Dictionary) -> void:
	if int(fighter.echo) != 0:
		return
	fighter.echo = 1
	fighter.echo_x = int(fighter.x) + (10000 if int(fighter.x) <= 0 else -10000)
	fighter.echo_z = fighter.z
	fighter.echo_facing = fighter.facing


func _compiled() -> String:
	return "surface %d, draw %d" % [Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE),
			Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)]


func _run(args: PackedStringArray) -> void:
	var seconds: float = float(args[0]) if args.size() > 0 else 20.0
	if seconds <= 0.0:
		printerr("Usage: ... -- <seconds per case, more than 0>")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.borderless = true
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	await process_frame
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	if args.size() > 1:
		_scene.fighters.assign(args[1].split(","))
	root.add_child(_scene)
	# Straight into a fight that never ends, so that no round gets in the way.
	_scene.session.state.phase = "fight"
	_scene.session.rules.combat.endless = 1
	var started: int = Time.get_ticks_msec()
	while _scene.effects.warming:
		await process_frame
	print("warm-up took %d ms" % (Time.get_ticks_msec() - started))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("adapter %s, viewport %s" % [RenderingServer.get_video_adapter_name(), root.size])
	_scene.input_source = _word
	var after_warm_up: String = _compiled()
	for level: int in [2, 1, 0]:
		for shown: bool in [true, false]:
			_scene.effects.set_quality(level)
			_scene.effects.effects.visible = shown
			_scene.effects.effects.screen.visible = shown
			# The same fight every time.
			_scene.session = _scene.Session.new(_scene.session.rules)
			_busy = Busy.new()
			await _measure("%s %s" % [["low", "medium", "high"][level],
					"with effects" if shown else "without"], seconds)
	print("pipelines compiled after warm-up: %s; at the end: %s" % [after_warm_up, _compiled()])
	print("Timing done")
	quit(0)


func _measure(label: String, seconds: float) -> void:
	for i: int in 30:
		await process_frame
	var times := PackedFloat32Array()
	var gpu: float = 0.0
	var spent: float = 0.0
	var before: int = Time.get_ticks_usec()
	while spent < seconds:
		await process_frame
		var now: int = Time.get_ticks_usec()
		var delta: float = float(now - before) / 1000000.0
		before = now
		spent += delta
		times.append(delta * 1000.0)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
	var total: float = 0.0
	for time: float in times:
		total += time
	times.sort()
	print("%s: %d frames, average %.2f ms, 95th %.2f, 99th %.2f, worst %.2f, render GPU avg %.2f ms" % [
			label, times.size(), total / times.size(), times[int(times.size() * 0.95)],
			times[int(times.size() * 0.99)], times[-1], gpu / times.size()])
