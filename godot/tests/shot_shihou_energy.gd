# Labelled strips of Shihou's Energy moves and Ultimate in a match, against
# Itsuki, from the match's own camera. Not a suite. Needs a window.
# Run: Godot --path godot --resolution 960x540 --script res://tests/shot_shihou_energy.gd --
#      <folder> [reduced]
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")
const Match := preload("res://sim/match.gd")

const CELL := Vector2i(480, 270)
const LARGE := Vector2i(960, 540)
const E: int = InputWord.ENERGY
const U: int = InputWord.ULTIMATE
const PILLAR: int = InputWord.RIGHT | InputWord.ENERGY
## Steps after the press; a scene tick is its step less the strike's start.
const SCENE: Array = [44, 76, 92, 102, 114, 120, 148, 180, 222, 256, 265, 274, 284, 296, 314, 332, 342, 353,
		372]
## page: the sheet a run's pictures go on. press: the word, or 0 for none. at:
## the steps to picture after the press. who: which player presses. energy: each
## bar. gap: meters apart. wall: the other stands against it.
const RUNS: Array = [
	{"page": "pebble", "press": E, "gap": 4.0, "at": [8, 17, 20, 23, 27, 32, 38, 50]},
	{"page": "pillar", "press": PILLAR, "gap": 6.0, "at": [10, 24, 31, 35, 40, 46, 52, 70]},
	{"page": "ultimate_strike", "press": U, "gap": 1.8, "at": [6, 14, 20, 23]},
	{"page": "ultimate_scene", "press": U, "gap": 1.8, "at": SCENE},
	{"page": "scene_player_two", "press": U, "who": 1, "gap": 1.8, "at": SCENE},
	{"page": "scene_at_wall", "press": U, "wall": true, "gap": 1.8, "at": SCENE},
	{"page": "jade", "press": 0, "gap": 3.0, "energy": 0, "at": [30], "note": "empty bar"},
	{"page": "jade", "press": 0, "gap": 3.0, "energy": 300, "at": [30], "note": "full bar"},
	{"page": "jade", "press": PILLAR, "gap": 3.0, "energy": 300, "at": [30], "note": "in the pillar"},
	{"page": "jade", "press": 0, "gap": 3.0, "energy": 300, "at": [30], "note": "mirror, both full",
			"fighters": ["shihou", "shihou"]},
	{"page": "jade", "press": 0, "gap": 3.0, "energy": 0, "at": [30], "note": "mirror, both empty",
			"fighters": ["shihou", "shihou"]},
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder> [reduced]")
		quit(1)
		return
	create_timer(500.0).timeout.connect(func() -> void:
		print("timed out")
		quit(1))
	var reduced: bool = args.has("reduced")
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
		var who: int = run.get("who", 0)
		var names: Array = run.get("fighters",
				["shihou", "itsuki"] if who == 0 else ["itsuki", "shihou"])
		var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
		scene.fighters.assign(names)
		root.add_child(scene)
		scene.session.rules.combat.endless = 1
		scene.set_physics_process(false)
		while scene.effects.warming:
			await process_frame
		scene.set_process(false)
		if reduced:
			scene.effects.effects.set_reduced_flash(true)
		scene.session.state = Match.new_state(scene.session.rules)
		scene.session.state.phase = "fight"
		scene._older = scene.session.state.duplicate(true)
		var gap: int = roundi(float(run.gap) * 10000.0)
		var places: Array[int] = [-gap / 2, gap / 2]
		if run.get("wall", false):
			places = [86000 - gap, 86000]
		for i: int in 2:
			var fighter: Dictionary = scene.session.state.fighters[i]
			fighter.x = places[i]
			fighter.energy = int(run.get("energy", 300))
		for i: int in 20:
			await _frame(scene, who, 0)
		var step: int = 0
		for at: int in run.at:
			while step < at:
				await _frame(scene, who, int(run.press) if step == 0 else 0)
				step += 1
			var state: Dictionary = scene.session.state
			var tick: String = "step %d" % step
			if int(state.scene_left) > 0:
				tick = "scene tick %d" % (330 - int(state.scene_left))
			elif state.fighters[who].attack != "":
				tick = "attack tick %d" % state.fighters[who].attack_tick
			label.text = "%s %s: %s" % [run.page, run.get("note", ""), tick]
			await process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			var cell: Vector2i = LARGE if run.page == "jade" else CELL
			shot.resize(cell.x, cell.y)
			if not pages.has(run.page):
				pages[run.page] = []
			pages[run.page].append(shot)
		scene.queue_free()
		await process_frame
	for name: String in pages:
		var shots: Array = pages[name]
		var cell: Vector2i = shots[0].get_size()
		var columns: int = 2 if name == "jade" else 4
		var page := Image.create_empty(cell.x * columns, cell.y * ceili(shots.size() / float(columns)),
				false, Image.FORMAT_RGBA8)
		for n: int in shots.size():
			page.blit_rect(shots[n], Rect2i(Vector2i.ZERO, cell),
					Vector2i((n % columns) * cell.x, (n / columns) * cell.y))
		var path: String = "%s/%s%s.png" % [args[0], name, "_reduced" if reduced else ""]
		page.save_png(path)
		print("saved ", path)
	quit()


func _frame(scene: Node, who: int, word: int) -> void:
	var words: Array = [0, 0]
	words[who] = word
	scene.step(words)
	scene.view.draw_between(scene._older, scene.session.state, 1.0)
	scene.effects.frame(1.0 / 60.0, false, scene.session.state, scene.session.rules)
	await process_frame
