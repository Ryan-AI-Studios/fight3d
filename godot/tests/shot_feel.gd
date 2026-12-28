# Picture strips of the walking legs and the kicks, made in a window. Not a
# suite. Run Godot windowed and pass: -- <folder for the pictures>
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")
const Units := preload("res://view/units.gd")

const K: int = InputWord.KICK
const R: int = InputWord.RIGHT
const L: int = InputWord.LEFT
const U: int = InputWord.UP
const D: int = InputWord.DOWN
const G: int = InputWord.GUARD
const J: int = InputWord.JUMP
const SIZE := Vector2i(440, 520)

var _scene: Node
var _camera: Camera3D
var _folder: String
var _failures: int = 0
var _size: Vector2i = SIZE


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder for the pictures>")
		quit(1)
		return
	_folder = args[0]
	_run()


func _reset(apart: float) -> void:
	if _scene != null:
		_scene.queue_free()
		await process_frame
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	# Straight into a fight that never ends, so that no round gets in the way.
	_scene.session.state.phase = "fight"
	_scene.session.rules.combat.endless = 1
	_scene.set_physics_process(false)
	# The match is covered until the effects are warmed up.
	while _scene.effects.warming:
		await process_frame
	# Nothing written over the pictures.
	for child: Node in _scene.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false
	var half: int = roundi(apart * 5000.0)
	_scene.session.state.fighters[0].x = -half
	_scene.session.state.fighters[1].x = half
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_scene.add_child(_camera)


func _play(word: int, ticks: int = 1) -> void:
	for i: int in ticks:
		_scene.step([word, 0])


# A piece of the window round player 1. from is where to look from, relative to
# the fighter; zero keeps the match's own camera.
func _take(from: Vector3) -> Image:
	_scene._older = _scene.session.state.duplicate(true)
	await process_frame
	var fighter: Dictionary = _scene.session.state.fighters[0]
	var at: Vector3 = Units.point(fighter.x, fighter.y, fighter.z) + Vector3.UP * 0.75
	if from != Vector3.ZERO:
		_camera.position = at + from
		_camera.look_at(at)
		_camera.make_current()
	for i: int in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var centre := Vector2i(root.get_camera_3d().unproject_position(at)
			* Vector2(image.get_size()) / root.get_visible_rect().size)
	var piece := Image.create(_size.x, _size.y, false, image.get_format())
	piece.blit_rect(image, Rect2i(centre - _size / 2, _size), Vector2i.ZERO)
	return piece


func _save(name: String, pieces: Array, columns: int) -> void:
	var rows: int = ceili(float(pieces.size()) / columns)
	var sheet := Image.create(_size.x * columns, _size.y * rows, false, pieces[0].get_format())
	for i: int in pieces.size():
		var at := Vector2i(i % columns, floori(float(i) / columns)) * _size
		sheet.blit_rect(pieces[i], Rect2i(Vector2i.ZERO, _size), at)
		sheet.fill_rect(Rect2i(at, Vector2i(2, _size.y)), Color.WHITE)
	var error: Error = sheet.save_png(_folder.path_join(name + ".png"))
	_failures += int(error != OK)
	print("saved %s: %s" % [name, error_string(error)])


func _strip(name: String, word: int, apart: float, warm: int, every: int, from: Vector3) -> void:
	await _reset(apart)
	_scene.view._bodies[1].visible = false
	# Seen standing first, as in a match.
	_play(0, 2)
	_play(word, warm)
	var pieces: Array = []
	for i: int in 8:
		_play(word if name != "sidestep" else 0, every)
		pieces.append(await _take(from))
	await _save(name, pieces, 8)


# A tapped dash above and the same direction held below, whole body, on the
# same ticks, from in front of the fighter.
func _dash_and_circle() -> void:
	var pieces: Array = []
	for held: bool in [false, true]:
		await _reset(4.0)
		_scene.view._bodies[1].visible = false
		_play(0, 2)
		var played: int = 0
		for tick: int in [1, 4, 6, 8, 10, 12, 15, 18]:
			while played < tick:
				_play(U if held or played == 0 else 0)
				played += 1
			pieces.append(await _take(Vector3(5.0, 0.6, 0.0)))
	await _save("dash-and-circle", pieces, 8)


# The wind-up and the hit of one kick, seen by the match camera.
func _kick(pieces: Array, name: String, before: Array, press: int,
		apart: float = 1.9) -> void:
	await _reset(apart)
	for part: Array in before:
		_play(part[0], part[1])
	_play(press)
	var move: Dictionary = _scene.session.rules.fighters[0].moves[name]
	for tick: int in [int(move.start) * 6 / 10, int(move.start)]:
		var fighter: Dictionary = _scene.session.state.fighters[0]
		while fighter.attack == name and int(fighter.attack_tick) < tick:
			_play(0)
			fighter = _scene.session.state.fighters[0]
		_failures += int(fighter.attack != name)
		pieces.append(await _take(Vector3.ZERO))


# One kick from before the press to after the last tick, twelve frames.
func _whole(name: String, before: Array, press: int, apart: float = 4.0, ticks: int = 0) -> void:
	await _reset(apart)
	_scene.view._bodies[1].visible = false
	_play(0, 2)
	for part: Array in before:
		_play(part[0], part[1])
	var total: int = ticks if ticks > 0 else int(_scene.session.rules.fighters[0].moves[name].total)
	var pieces: Array = [await _take(Vector3.ZERO)]
	_play(press)
	var played: int = 1
	for i: int in 11:
		var tick: int = 1 + roundi((total + 2) * (i + 1) / 12.0)
		_play(0, tick - played)
		played = tick
		pieces.append(await _take(Vector3.ZERO))
	await _save("kick-" + name.to_lower().replace(" ", "-"), pieces, 6)


func _run() -> void:
	await process_frame
	var side := Vector3(0.0, 0.4, 6.0)
	var front := Vector3(6.0, 0.9, 0.0)
	await _strip("run-toward", R, 16.0, 30, 5, side)
	await _reset(4.0)
	await _strip("sidestep", U, 4.0, 1, 2, front)
	await _strip("run-sideways", U, 6.0, 30, 3, front)
	await _dash_and_circle()
	var high: Array = []
	await _kick(high, "Heel", [], K)
	await _kick(high, "Back Heel", [], L | K)
	await _kick(high, "Gate Kick", [], R | K)
	await _kick(high, "Ankle Tap", [], D | K)
	await _save("kicks-high-mid-low", high, 4)
	var rest: Array = []
	await _kick(rest, "Flying Knee", [], U | K)
	await _kick(rest, "Slide", [[R, 24]], R | K, 7.0)
	await _kick(rest, "Air Kick", [[J, 1], [0, 6]], K)
	await _save("kicks-others", rest, 2)
	# A rising cut in mid swing, and a low vertical at the end of its swing.
	var blades: Array = []
	for case: Array in [[L | InputWord.VERTICAL, 20], [D | InputWord.VERTICAL, 27]]:
		await _reset(2.6)
		_play(case[0])
		_play(0, case[1] - 1)
		blades.append(await _take(Vector3.ZERO))
	await _save("blades-near-the-floor", blades, 2)
	await _whole("Heel", [], K)
	await _whole("Back Heel", [], L | K)
	await _whole("Gate Kick", [], R | K)
	await _whole("Ankle Tap", [], D | K)
	await _whole("Flying Knee", [], U | K)
	await _whole("Slide", [[R, 24]], R | K, 7.0)
	await _whole("Air Kick", [[J, 1], [0, 6]], K, 4.0, 24)
	# Each attack from the air at the top of a jump, the opponent in frame.
	_size = Vector2i(760, 560)
	var aimed: Array = []
	for case: Array in [["Air Kick", K], ["Air Cut", InputWord.HORIZONTAL],
			["Air Drop", InputWord.VERTICAL]]:
		await _reset(1.2)
		_play(J)
		_play(0, 8)
		_play(case[1])
		var move: Dictionary = _scene.session.rules.fighters[0].moves[case[0]]
		var last: int = int(move.start) + int(move.live) - 1
		while _scene.session.state.fighters[0].attack == case[0] \
				and int(_scene.session.state.fighters[0].attack_tick) < last:
			_play(0)
		_failures += int(_scene.session.state.fighters[0].attack != case[0])
		aimed.append(await _take(Vector3.ZERO))
	await _save("aimed-from-the-air", aimed, 3)
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)
