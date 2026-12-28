# Saves strips of the finished model beside its stand-in from the match camera,
# and the hands close up. Needs the private art and a window:
# godot --path godot --script res://tests/shot_models.gd -- <folder>
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const MatchView := preload("res://view/match_view.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const NEAR: int = 7000
const FAR: int = 27000
## Name, half the ticks' words as [word, ticks] for each player, how far apart
## each side starts from the middle, the state awaited of player 1 ("" for none)
## and the ticks after it.
const STRIPS: Dictionary = {
	"run-and-cut": [
		["guard", [[0, 30]], [], FAR, "", 0],
		["run", [[Kit.R, 26]], [], FAR, "", 0],
		["run", [[Kit.R, 30]], [], FAR, "", 0],
		["run", [[Kit.R, 34]], [], FAR, "", 0],
		["run", [[Kit.R, 41]], [], FAR, "", 0],
		["cut, wound up", [[0, 30], [H, 9]], [], NEAR, "", 0],
		["cut, landing", [[0, 30], [H, 1], [0, 13]], [], NEAR, "", 0],
	],
	"states-1": [
		["circling", [[Kit.U, 40]], [], FAR, "", 0],
		["dash", [[0, 20], [Kit.U, 1], [0, 5]], [], FAR, "", 0],
		["jump", [[0, 10], [Kit.J, 1], [0, 14]], [], FAR, "", 0],
		["duck", [[Kit.D, 30]], [], FAR, "", 0],
		["guard held", [[Kit.G, 30]], [], FAR, "", 0],
		["block", [[Kit.G, 90]], [[0, 10], [H, 1]], NEAR, "blockstun", 4],
		["long lunge", [[0, 30], [Kit.R | V, 1], [0, 18]], [], NEAR, "", 0],
	],
	"states-2": [
		["hit", [[0, 90]], [[0, 10], [H, 1]], NEAR, "stagger", 6],
		["launched", [[0, 90]], [[0, 10], [Kit.R | V, 1]], NEAR, "launched", 14],
		["falling", [[0, 90]], [[0, 10], [Kit.R | H, 1]], NEAR, "fall", 12],
		["lying", [[0, 200]], [[0, 10], [Kit.R | H, 1]], NEAR, "lie", 8],
		["rolling", [[0, 60], [Kit.U, 90]], [[0, 10], [Kit.R | H, 1]], NEAR, "roll", 10],
		["getting up", [[0, 200]], [[0, 10], [Kit.R | H, 1]], NEAR, "rise", 12],
		["low sweep", [[0, 30], [Kit.D | H, 1], [0, 21]], [], NEAR, "", 0],
	],
}
const CROP := Vector2i(440, 520)

var _view: MatchView
var _folder: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920, 1080)
	for strip: String in STRIPS:
		var moments: Array = STRIPS[strip]
		var all := Image.create(CROP.x * moments.size(), CROP.y * 3, false, Image.FORMAT_RGB8)
		for column: int in moments.size():
			await _moment(moments[column], all, column)
		all.save_png(_folder.path_join("strip-%s.png" % strip))
		print("saved strip-", strip)
	quit()


static func _words(script: Array) -> Array[int]:
	var out: Array[int] = []
	for part: Array in script:
		for i: int in int(part[1]):
			out.append(part[0])
	return out


func _moment(moment: Array, all: Image, column: int) -> void:
	var kit := Kit.new()
	_view = MatchView.new()
	root.add_child(_view)
	_view.build(kit.rules)
	for i: int in 2:
		if _view.model(i) != null:
			_view.model(i).set_process(false)
	kit.place(0, -int(moment[3]), 0)
	kit.place(1, int(moment[3]), 0)
	var first: Array[int] = _words(moment[1])
	var second: Array[int] = _words(moment[2])
	var since: int = -1
	var older: Dictionary = kit.state.duplicate(true)
	_view.draw_between(older, older, 1.0)
	for tick: int in first.size():
		older = kit.state.duplicate(true)
		kit.hold(first[tick], second[tick] if tick < second.size() else 0)
		_view.draw_between(older, kit.state, 1.0)
		for i: int in 2:
			if _view.model(i) != null:
				_view.model(i).cloth.update(1.0 / 60.0, 0.0)
		if moment[4] != "" and (since >= 0 or kit.fighter(0).action == moment[4]):
			since += 1
			if since >= int(moment[5]):
				break
	if moment[4] != "" and since < 0:
		print("never saw ", moment[4])
	for shown: int in 2:
		_show_model(shown == 0)
		var picture: Image = await _capture()
		var camera: Camera3D = root.get_camera_3d()
		_put(all, Vector2i(column, shown), picture,
				camera.unproject_position(_view.body(0).position + Vector3.UP * 0.95))
	_show_model(true)
	# The hands from a little in front and to the side.
	var joints: Dictionary = _view.body(0).call("joints")
	var sword: Transform3D = joints.sword
	var hands: Vector3 = _view.body(0).global_transform * (sword.origin - sword.basis.x * 0.07)
	var camera: Camera3D = root.get_camera_3d()
	var front: Vector3 = _view.body(0).global_basis.x
	var side: Vector3 = _view.body(0).global_basis.z
	camera.fov = 34.0
	camera.look_at_from_position(hands + (front * 0.6 + side * 1.0 + Vector3.UP * 0.45), hands)
	var close: Image = await _capture()
	_put(all, Vector2i(column, 2), close, Vector2(960, 540))
	_view.queue_free()
	await process_frame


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


func _put(sheet: Image, cell: Vector2i, picture: Image, middle: Vector2) -> void:
	var scale: float = picture.get_width() / float(root.get_visible_rect().size.x)
	sheet.blit_rect(picture, Rect2i(Vector2i(middle * scale) - CROP / 2, CROP), CROP * cell)
