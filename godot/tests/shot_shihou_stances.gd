# Labelled strips of Shihou's Perch, Long Staff and techniques in a match with
# real presses, from the match's own camera, and Perch also from the front.
# Not a suite. Needs a window.
# Run: Godot --path godot --resolution 960x540 --script res://tests/shot_shihou_stances.gd --
#      <folder> [page ...]
# With CLOSE in the environment the camera stands close to player one, and to his
# stone copy while there is one.
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")
const Match := preload("res://sim/match.gd")
const Units := preload("res://view/units.gd")

const CELL := Vector2i(640, 360)
## Player one starts on the left.
const AWAY_K: int = InputWord.LEFT | InputWord.KICK
const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK
const CLIMB: Array = [[AWAY_K, 1]]
const AWAY_E: int = InputWord.LEFT | InputWord.ENERGY
## Stone Echo cast, a walk back out of the way and a Pole Drop.
const ECHO: Array = [[AWAY_E, 1], [0, 40], [InputWord.LEFT, 30], [0, 4], [V, 1]]
## page: the picture it goes on; runs that share one are rows of it, in order. words: what player one holds, as [word, ticks].
## other: the same for player two. at: the steps to picture. gap: meters apart.
## wall: Shihou's back is to it. front: seen from where the opponent stands.
## energy: player one starts with a full bar.
const RUNS: Array = [
	{"page": "perch_side", "words": CLIMB, "at": [3, 7, 10, 14, 40, 70, 100, 130]},
	{"page": "perch_front", "words": CLIMB, "front": true, "at": [3, 7, 10, 14, 40, 70, 100, 130]},
	{"page": "perch_wall", "words": CLIMB, "wall": true, "at": [3, 7, 10, 14, 40, 70, 100, 130]},
	{"page": "perch_under", "words": CLIMB, "gap": 1.9, "other": [[0, 20], [H, 1]],
			"at": [20, 30, 34, 37, 40, 44, 52, 60]},
	{"page": "perch_reached", "words": CLIMB, "gap": 1.8, "other": [[0, 20], [InputWord.DOWN | H, 1]],
			"at": [30, 38, 41, 43, 46, 52, 64, 80]},
	{"page": "perch_reached", "words": CLIMB, "gap": 1.8, "other": [[0, 20], [V, 1]],
			"at": [30, 34, 37, 39, 42, 48, 60, 76]},
	{"page": "perch_circling", "words": [[AWAY_K, 1], [0, 29], [H, 1]], "gap": 1.8,
			"at": [32, 39, 43, 46, 49, 52, 58, 68]},
	{"page": "perch_felled", "words": [[AWAY_K, 1], [0, 29], [V, 1]], "gap": 2.6,
			"at": [32, 42, 48, 51, 54, 60, 72, 86]},
	{"page": "perch_dive", "words": [[AWAY_K, 1], [0, 29], [K, 1]], "gap": 2.0,
			"at": [32, 37, 41, 44, 47, 52, 58, 68]},
	{"page": "perch_hop", "words": [[AWAY_K, 1], [0, 29], [InputWord.GUARD, 1]],
			"at": [30, 32, 34, 36, 38, 40, 42, 46]},
	# Each pair is one page at the same ticks: the plain blow above, the long below.
	{"page": "swing", "words": [[H, 1]], "gap": 3.0, "at": [6, 10, 13, 16, 19, 22, 26, 34]},
	{"page": "swing", "words": [[H, 14]], "gap": 3.0, "at": [6, 10, 13, 16, 19, 22, 26, 34]},
	{"page": "drop", "words": [[V, 1]], "gap": 3.0, "at": [6, 10, 14, 18, 23, 27, 34, 46]},
	{"page": "drop", "words": [[V, 14]], "gap": 3.0, "at": [6, 10, 14, 18, 23, 27, 34, 46]},
	{"page": "false_step", "words": [[InputWord.DOWN, 1], [InputWord.RIGHT | K, 1]], "gap": 1.8,
			"at": [2, 6, 9, 12, 15, 18, 22, 27]},
	{"page": "echo_cast", "words": [[AWAY_E, 1]], "gap": 1.8, "energy": true,
			"at": [4, 12, 19, 20, 26, 34, 40, 52]},
	{"page": "echo_strike", "copy": true, "words": ECHO, "gap": 1.8, "energy": true,
			"at": [80, 92, 100, 106, 110, 114, 122, 134]},
	# Left alone, the copy stands and then crumbles at the end of its time.
	{"page": "echo_stand", "copy": true, "words": [[AWAY_E, 1], [0, 40], [InputWord.LEFT, 30]], "gap": 1.8,
			"energy": true, "at": [60, 90, 110, 113, 116, 119, 123, 130]},
	# Struck before the copy has anything to repeat, and it crumbles.
	{"page": "echo_crumble", "copy": true, "words": [[AWAY_E, 1]], "gap": 1.8, "energy": true,
			"other": [[0, 42], [InputWord.LEFT, 22], [H, 1]],
			"at": [52, 66, 76, 80, 84, 88, 94, 104]},
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder> [page ...]")
		quit(1)
		return
	create_timer(500.0).timeout.connect(func() -> void:
		print("timed out")
		quit(1))
	var label := Label.new()
	label.position = Vector2(12.0, 150.0)
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.add_child(label)
	root.add_child(layer)
	var pages: Dictionary = {}
	for run: Dictionary in RUNS:
		if args.size() > 1 and not args.slice(1).has(run.page):
			continue
		if not pages.has(run.page):
			pages[run.page] = [] as Array[Image]
		(pages[run.page] as Array[Image]).append_array(await _strip(run, label))
	for name: String in pages:
		_save(pages[name], "%s/%s.png" % [args[0], name])
	quit()


func _strip(run: Dictionary, label: Label) -> Array[Image]:
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	scene.fighters.assign(["shihou", "itsuki"])
	root.add_child(scene)
	scene.session.rules.combat.endless = 1
	scene.set_physics_process(false)
	while scene.effects.warming:
		await process_frame
	scene.set_process(false)
	scene.session.state = Match.new_state(scene.session.rules)
	scene.session.state.phase = "fight"
	scene._older = scene.session.state.duplicate(true)
	var gap: int = roundi(float(run.get("gap", 3.0)) * 10000.0)
	var places: Array[int] = [-gap / 2, gap / 2]
	if run.get("wall", false):
		places = [-86000, gap - 86000]
	for i: int in 2:
		scene.session.state.fighters[i].x = places[i]
	if run.get("energy", false):
		scene.session.state.fighters[0].energy = 300
	for i: int in 20:
		await _frame(scene, 0, 0)
	var words: Array = _spread(run.words)
	var other: Array = _spread(run.get("other", []))
	var shots: Array[Image] = []
	var step: int = 0
	for at: int in run.at:
		while step < at:
			await _frame(scene, words[step] if step < words.size() else 0,
					other[step] if step < other.size() else 0)
			step += 1
		var fighter: Dictionary = scene.session.state.fighters[0]
		var doing: String = "%s %d" % [fighter.action, fighter.action_tick]
		if fighter.attack != "":
			doing = "%s%s, tick %d" % ["long " if int(fighter.long) != 0 else "", fighter.attack,
					fighter.attack_tick]
		label.text = "%s: step %d, %s" % [run.page, step, doing]
		if run.get("front", false):
			var camera: Camera3D = root.get_camera_3d()
			var here: Vector3 = (scene.view.body(0) as Node3D).position
			var there: Vector3 = (scene.view.body(1) as Node3D).position
			var toward: Vector3 = (there - here).normalized()
			(scene.view.body(1) as Node3D).visible = false
			if scene.view.model(1) != null:
				(scene.view.model(1) as Node3D).visible = false
			camera.look_at_from_position(here + toward * 7.0 + Vector3.UP * 2.0,
					here + Vector3.UP * 1.9)
		if OS.has_environment("CLOSE"):
			_close(scene, run.get("copy", false))
		await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.resize(CELL.x, CELL.y)
		shots.append(shot)
	scene.queue_free()
	await process_frame
	return shots


# Beside player one and his copy, or the copy alone and then where it stood, from
# the side the match camera is on.
func _close(scene: Node, alone: bool) -> void:
	var camera: Camera3D = root.get_camera_3d()
	var fighter: Dictionary = scene.session.state.fighters[0]
	var at: Vector3 = (scene.view.body(0) as Node3D).position
	if int(fighter.echo) != 0:
		var copy: Vector3 = Units.point(fighter.echo_x, 0, fighter.echo_z)
		scene.set_meta("copy", copy)
		at = copy if alone else (at + copy) * 0.5
	elif alone:
		at = scene.get_meta("copy", at)
	var side: Vector3 = (camera.position - at) * Vector3(1.0, 0.0, 1.0)
	camera.look_at_from_position(at + side.normalized() * 3.0 + Vector3.UP * 1.5,
			at + Vector3.UP * 0.8)


func _save(shots: Array[Image], path: String) -> void:
	var page := Image.create_empty(CELL.x * 4, CELL.y * ceili(shots.size() / 4.0), false,
			Image.FORMAT_RGBA8)
	for n: int in shots.size():
		page.blit_rect(shots[n], Rect2i(Vector2i.ZERO, CELL),
				Vector2i((n % 4) * CELL.x, (n / 4) * CELL.y))
	page.save_png(path)
	print("saved ", path)


# [[word, ticks]] as one word a tick.
func _spread(parts: Array) -> Array:
	var words: Array = []
	for part: Array in parts:
		for i: int in int(part[1]):
			words.append(part[0])
	return words


func _frame(scene: Node, word: int, other: int) -> void:
	scene.step([word, other])
	scene.view.draw_between(scene._older, scene.session.state, 1.0)
	scene.effects.frame(1.0 / 60.0, false, scene.session.state, scene.session.rules)
	await process_frame
