# Saves strips of the finished model beside its stand-in from the match camera,
# and the hands close up. Needs the private art and a window:
# godot --path godot --script res://tests/shot_models.gd -- <folder>
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const MatchView := preload("res://view/match_view.gd")

## Name, words of player 1 as [word, ticks], ticks between the two fighters.
const MOMENTS: Array = [
	["guard", [[0, 30]]],
	["run", [[Kit.R, 34]]],
	["run, next step", [[Kit.R, 41]]],
	["cut, wound up", [[0, 30], [InputWord.HORIZONTAL, 9]]],
	["cut, landing", [[0, 30], [InputWord.HORIZONTAL, 1], [0, 13]]],
	["cut, carried through", [[0, 30], [InputWord.HORIZONTAL, 1], [0, 19]]],
]
const CROP := Vector2i(440, 520)

var _view: MatchView
var _folder: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920, 1080)
	var rows: Array[Image] = [_sheet(), _sheet()]
	var close: Image = _sheet()
	for column: int in MOMENTS.size():
		var kit := Kit.new()
		_view = MatchView.new()
		root.add_child(_view)
		_view.build(kit.rules)
		kit.place(0, -16000 if column > 2 else -30000, 0)
		kit.place(1, 2000 if column > 2 else 24000, 0)
		var older: Dictionary = kit.state.duplicate(true)
		for part: Array in MOMENTS[column][1]:
			for i: int in int(part[1]):
				older = kit.state.duplicate(true)
				kit.hold(part[0], 0)
				_view.observe(kit.state)
		_view.draw_between(older, kit.state, 1.0)
		for shown: int in 2:
			_show_model(shown == 0)
			var picture: Image = await _capture()
			var camera: Camera3D = root.get_camera_3d()
			var middle: Vector2 = camera.unproject_position(_view.body(0).position + Vector3.UP * 0.95)
			_put(rows[shown], column, picture, middle)
		_show_model(true)
		# The hands from a little in front and to the side.
		var joints: Dictionary = _view.body(0).call("joints")
		var sword: Transform3D = joints.sword
		var hands: Vector3 = _view.body(0).global_transform * (sword.origin - sword.basis.x * 0.07)
		var camera: Camera3D = root.get_camera_3d()
		var front: Vector3 = _view.body(0).global_basis.x
		var side: Vector3 = _view.body(0).global_basis.z
		camera.fov = 30.0
		camera.look_at_from_position(hands + (front * 0.6 + side * 1.0 + Vector3.UP * 0.45), hands)
		var picture: Image = await _capture()
		_put(close, column, picture, Vector2(960, 540))
		_view.queue_free()
		await process_frame
	var all := Image.create(CROP.x * MOMENTS.size(), CROP.y * 3, false, Image.FORMAT_RGB8)
	var sheets: Array[Image] = [rows[0], rows[1], close]
	for row: int in 3:
		all.blit_rect(sheets[row], Rect2i(Vector2i.ZERO, sheets[row].get_size()), Vector2i(0, CROP.y * row))
	all.save_png(_folder.path_join("strip-guard-run-cut.png"))
	print("saved ", all.get_size())
	quit()


func _show_model(shown: bool) -> void:
	for i: int in 2:
		var model: Node3D = _view.model(i)
		if model != null:
			model.visible = shown
		for shape: Node in _view.body(i).find_children("*", "GeometryInstance3D", true, false):
			(shape as GeometryInstance3D).visible = not shown


func _capture() -> Image:
	for i: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	return picture


func _sheet() -> Image:
	return Image.create(CROP.x * MOMENTS.size(), CROP.y, false, Image.FORMAT_RGB8)


func _put(sheet: Image, column: int, picture: Image, middle: Vector2) -> void:
	var scale: float = picture.get_width() / float(root.get_visible_rect().size.x)
	var from := Vector2i(middle * scale) - CROP / 2
	sheet.blit_rect(picture, Rect2i(from, CROP), Vector2i(CROP.x * column, 0))
