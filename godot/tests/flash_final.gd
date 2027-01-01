# Counts flashing around the Final Stroke as flash_match.gd does, or times its
# frames and counts the shaders built during it. Not a suite. It needs a window:
#   --resolution 768x432 --fixed-fps 60 ... -- normal  (or reduced, low, moon, moonred, moonlow)
#   --resolution 1920x1080 ... -- perf  (or moonperf)
# The moon modes have the staff fighter win, the others the swordsman; a second
# word names the two instead.
extends SceneTree

const FlashCount := preload("res://tests/flash_count.gd")
const Front := preload("res://modes/front.gd")
const MatchMode := preload("res://modes/match_mode.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const AREAS: Array[float] = [0.2, 0.05, 0.025]

var _front: Front
var _game: MatchMode
var _words: Array[int] = [0, 0]
var _mode: String = ""
var _failed: bool = false
var _meters: Array = []
var _times: PackedFloat32Array = []
var _gpu: PackedFloat32Array = []


func _initialize() -> void:
	_run(OS.get_cmdline_user_args())


func _run(args: PackedStringArray) -> void:
	_mode = args[0] if not args.is_empty() else ""
	if not _mode in ["normal", "reduced", "low", "perf", "moon", "moonred", "moonlow", "moonperf"]:
		printerr("Usage: ... -- normal, reduced, low, perf, moon, moonred, moonlow or moonperf")
		quit(1)
		return
	await process_frame
	if not _mode.ends_with("perf") and not await FlashCount.steady(self):
		return
	if _mode.ends_with("perf"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		root.borderless = true
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		DisplayServer.window_set_position(Vector2i(-4000, -4000))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	_front = Front.new()
	_front.save_folder = "user://flash_final"
	DirAccess.make_dir_recursive_absolute(_front.save_folder)
	root.add_child(_front)
	# What is pressed once the winner can move: [case, winner, ticks into the
	# scene at which Jump skips it, or -1 to leave it, or -2 for no stroke].
	for case: Array in [["stroke, player 1", 0, -1], ["stroke, player 2", 1, -1],
			["skipped at 1.5 s", 0, 90], ["skipped at 2.8 s", 0, 170],
			["skipped on his back", 0, 250], ["let pass", 0, -2]]:
		await _case(str(case[0]), int(case[1]), int(case[2]))
	quit(1 if _failed else 0)


func _case(label: String, winner: int, skip: int) -> void:
	var pair: Array = ["shihou", "itsuki"] if _mode.begins_with("moon") else ["itsuki", "shihou"]
	# A second word names the two instead, such as shihou,shihou.
	var named: PackedStringArray = OS.get_cmdline_user_args()
	if named.size() > 1:
		pair = Array(named[1].split(","))
	if winner == 1:
		pair.reverse()
	print("FIGHTERS|%s|%s" % [label, ",".join(pair)])
	_front.fighters.chosen.assign(pair)
	_front.start("two")
	_game = _front.running
	_game.set_physics_process(false)
	_words = [0, 0]
	_game.input_source = func(player: int) -> int: return _words[player]
	_game.hub_node.hub.joining = true
	for key: int in [KEY_J, KEY_KP_1]:
		var press := InputEventKey.new()
		press.physical_keycode = key as Key
		press.pressed = true
		_game.hub_node.hub.handle(press)
	while _game.effects.warming:
		await process_frame
	_game.effects.effects.set_reduced_flash(_mode in ["reduced", "moonred"])
	if _mode.ends_with("low"):
		_game.effects.set_quality(0)
	for i: int in 100:
		await _tick(false)
	var state: Dictionary = _game.session.state
	state.wins = [2, 2]
	state.fighters[0].x = -7500
	state.fighters[1].x = 7500
	var loser: Dictionary = state.fighters[1 - winner]
	loser.health = 1
	loser.action = "stagger"
	loser.stun = 60
	_meters = AREAS.map(func(area: float) -> RefCounted: return FlashCount.new(area))
	_times.clear()
	_gpu.clear()
	var built: int = _built()
	Attacks.begin(state.fighters[winner], loser,
			_game.session.rules.fighters[state.fighters[winner].who].by_input["V"], true)
	for i: int in 90:
		await _tick(true)
		if _game.session.state.phase == "finish":
			break
	for i: int in 60:
		await _tick(true)
	if skip != -2:
		var toward: int = InputWord.RIGHT if winner == 0 else InputWord.LEFT
		for step: Array in [[InputWord.DOWN, 2], [0, 1], [toward | InputWord.ENERGY, 3]]:
			_words[winner] = step[0]
			for i: int in int(step[1]):
				await _tick(true)
		_words[winner] = 0
	var length: int = 0
	var before: int = 0
	var skipped: bool = false
	for i: int in 420:
		var left: int = _game.session.state.scene_left
		length = maxi(length, left)
		skipped = skipped or before > 1 and left == 0
		before = left
		_words[winner] = InputWord.JUMP if skip > 0 and left > 0 and length - left >= skip else 0
		await _tick(true)
	_words[winner] = 0
	if (length > 0) == (skip == -2) or skipped != (skip > 0):
		_failed = true
		printerr(label + ": the case did not happen")
	_report(label, _built() - built)
	_front.back()
	await process_frame


func _built() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
			+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))


func _tick(measured: bool) -> void:
	var started: int = Time.get_ticks_usec()
	_game._physics_process(1.0 / 60.0)
	await process_frame
	await RenderingServer.frame_post_draw
	if not measured:
		return
	if _mode.ends_with("perf"):
		_times.append((Time.get_ticks_usec() - started) / 1000.0)
		_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		return
	var values: PackedFloat32Array = FlashCount.luminances(root.get_texture().get_image())
	for meter: RefCounted in _meters:
		meter.add(values)


func _report(label: String, built: int) -> void:
	if _mode.ends_with("perf"):
		var order: Array = range(_times.size())
		order.sort_custom(func(a: int, b: int) -> bool: return _times[a] > _times[b])
		var worst: Array = order.slice(0, 3).map(func(i: int) -> String: return "%.1f at %d" % [_times[i], i])
		_times.sort()
		_gpu.sort()
		print("%s: %d frames, ms median %.2f, 99th %.2f, worst %s; gpu median %.2f, worst %.2f; pipelines built %d"
				% [label, _times.size(), _times[_times.size() / 2], _times[int(_times.size() * 0.99)], worst,
				_gpu[_gpu.size() / 2], _gpu[-1], built])
		return
	for n: int in AREAS.size():
		var meter: RefCounted = _meters[n]
		print("%s | %s | over %.1f%%: %d changes, %.1f flashes/s, widest %.1f%%, next %.2f%%, at %s" % [_mode, label,
				AREAS[n] * 100.0, meter.changes.size(), meter.flashes_in_a_second(), meter.widest * 100.0,
				meter.nearest() * 100.0, meter.changes])
