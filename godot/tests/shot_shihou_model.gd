# Sheets of Shihou's finished model beside his stand-in, from the match camera,
# every panel labelled. Needs the private art and a window:
# godot --path godot --script res://tests/shot_shihou_model.gd -- --out=folder
#     --name=sheet --cases=moves|states|<names> [--close=front|side|hands|back|sash]
#     [--model-only] [--moments=3] [--ticks=5-18]
# A case is a move's name or an action.
extends SceneTree

const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")

const CELL := Vector2i(660, 500)
## Every action but an attack, and how long it is played.
const STATES: Dictionary = {"idle": 40, "guard": 24, "duck": 24, "walk": 30, "blockstun": 16,
	"takeoff": 4, "air": 30, "land": 6, "dash": 16, "run": 40, "throw": 24, "holding": 20,
	"held": 20, "toss": 20, "broke": 20, "deflect": 24, "stagger": 24, "launched": 30, "fall": 24,
	"lie": 30, "roll": 30, "rise": 30, "dazed": 40}

var _view: MatchView
var _label: Label
var _close: String = ""
var _only: bool = false
var _moments: int = 5
## Every tick from one to another instead of the moments.
var _ticks := Vector2i.ZERO
var _pair: Array[String] = ["shihou", "itsuki"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = "."
	var sheet: String = "sheet"
	var cases: PackedStringArray = ["idle"]
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		if arg.begins_with("--out="):
			out = value
		elif arg.begins_with("--name="):
			sheet = value
		elif arg.begins_with("--cases="):
			cases = value.split(",", false)
		elif arg.begins_with("--close="):
			_close = value
		elif arg.begins_with("--ticks="):
			_ticks = Vector2i(int(value.get_slice("-", 0)), int(value.get_slice("-", 1)))
			_moments = _ticks.y - _ticks.x + 1
		elif arg.begins_with("--moments="):
			_moments = int(value)
		elif arg.begins_with("--pair="):
			_pair.assign(value.split(",", false))
		elif arg == "--model-only":
			_only = true
	if _ticks != Vector2i.ZERO:
		_moments = _ticks.y - _ticks.x + 1
	root.size = Vector2i(1920, 1080)
	var kit := Kit.new(_pair)
	if cases == PackedStringArray(["moves"]):
		cases = PackedStringArray(kit.rules.fighters[0].moves.keys())
	elif cases == PackedStringArray(["states"]):
		cases = PackedStringArray(STATES.keys())
	var sides: int = 1 if _only else 2
	var page := Image.create(CELL.x * _moments * sides, CELL.y * cases.size(), false, Image.FORMAT_RGB8)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 19)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	layer.add_child(_label)
	for row: int in cases.size():
		await _case(kit.rules, cases[row], page, row)
		print("done ", cases[row])
	page.save_png("%s/%s.png" % [out, sheet])
	print("saved %s/%s.png" % [out, sheet])
	quit()


# Plays one case from its first tick, so that cloth and tail have their past, and
# pictures the moments on the way.
func _case(rules: Dictionary, name: String, page: Image, row: int) -> void:
	_view = MatchView.new()
	root.add_child(_view)
	_view.build(rules)
	for i: int in 2:
		if _view.model(i) != null:
			_view.model(i).set_process(false)
	var moves: Dictionary = rules.fighters[0].moves
	var kit := Kit.new(_pair)
	var move: Dictionary = moves.get(name, {})
	var frames: Array = []
	var total: int = STATES.get(name, 24)
	if not move.is_empty():
		var end: int = int(move.start) + int(move.live) - 1
		total = int(move.total)
		frames = [["drawn back", maxi(int(move.start) - 5, 1)],
				["about to hit", maxi(int(move.start) - 2, 1)], ["hit", int(move.start)],
				["carried on", mini(end + 4, total)], ["recovering", end + int(move.rest) * 7 / 10]]
	else:
		for n: int in _moments:
			frames.append(["at", maxi(total * (n * 2 + 1) / (_moments * 2), 1)])
	if _ticks != Vector2i.ZERO:
		frames = []
		for n: int in _moments:
			frames.append(["at", _ticks.x + n])
		total = maxi(total, _ticks.y)
	frames = frames.slice(0, _moments)
	frames.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	var apart: int = int(move.reach) + 2000 if not move.is_empty() else 27000
	var older: Dictionary = kit.state.duplicate(true)
	var taken: int = 0
	for tick: int in range(1, total + 1):
		var state: Dictionary = _state(kit, name, move, tick, apart)
		_view.draw_between(older, state, 1.0)
		_settle()
		while taken < frames.size() and frames[taken][1] <= tick:
			await _picture(page, Vector2i(taken, row), older, state,
					"%s: %s, tick %d" % [name, frames[taken][0], tick])
			taken += 1
		older = state
	_view.queue_free()
	await process_frame


func _state(kit: Kit, name: String, move: Dictionary, tick: int, apart: int) -> Dictionary:
	var state: Dictionary = kit.state.duplicate(true)
	state.tick += tick
	state.fighters[0].x = 0
	state.fighters[1].x = apart
	state.fighters[0].z = 0
	state.fighters[1].z = 0
	state.fighters[0].facing = 0
	state.fighters[1].facing = int(Units.TURN) >> 1
	var fighter: Dictionary = state.fighters[0]
	fighter.action_tick = tick
	if not move.is_empty():
		fighter.action = "attack"
		fighter.attack = name
		fighter.attack_tick = tick
		if move.direction == "air":
			fighter.y = 6000
		elif move.direction == "up" and tick >= int(kit.rules.combat.up_off_ground_from) \
				and tick <= int(move.start) + int(move.live) - 1:
			fighter.y = kit.rules.combat.up_height
		return state
	fighter.action = name
	if name in ["walk", "run", "dash"]:
		# Both go, so that neither passes through the other.
		fighter.x = tick * (450 if name == "walk" else 1100)
		state.fighters[1].x += fighter.x
	if name == "air":
		fighter.y = int(sin(PI * tick / 31.0) * 6000.0)
	return state


func _settle() -> void:
	for i: int in 2:
		if _view.model(i) != null:
			_view.model(i).settle(1.0 / 60.0)


func _picture(page: Image, cell: Vector2i, older: Dictionary, state: Dictionary,
		text: String) -> void:
	var sides: int = 1 if _only else 2
	for side: int in sides:
		var stand: bool = sides == 2 and side == 0
		_show(stand)
		_view.draw_between(older, state, 1.0)
		var camera: Camera3D = root.get_camera_3d()
		var body: Node3D = _view.body(0)
		var model: Node3D = _view.model(0)
		var hips: Vector3 = body.global_transform * (body.call("joints").hips as Transform3D).origin
		var middle := Vector3(hips.x, body.position.y + 0.8, hips.z)
		if _close != "":
			camera.fov = 34.0
			var from := Vector3(2.4, 0.5, 1.2)
			if _close == "side":
				from = Vector3(0.0, 0.4, 5.0)
			elif _close == "sash":
				# His right side, from a little before him: the long end hangs there.
				middle = hips + Vector3.DOWN * 0.1
				from = Vector3(0.7, 0.45, 2.4)
			elif _close == "back":
				from = Vector3(-2.2, 0.7, 1.8)
			elif _close == "hands":
				var staff: Variant = body.call("joints").get("staff")
				if staff != null:
					middle = body.global_transform * (staff as Transform3D).origin
				from = Vector3(0.9, 0.5, 1.0)
			camera.look_at_from_position(middle + from, middle)
		_label.text = "%s%s" % [text, "" if sides == 1 else (", stand-in" if stand else ", model")]
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = root.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		# On a scaled screen the picture is bigger than the window says.
		var seen := Vector2i(root.get_visible_rect().size)
		shot.resize(seen.x, seen.y)
		var at: Vector2i = Vector2i(camera.unproject_position(middle)) - CELL / 2
		at = at.clamp(Vector2i.ZERO, shot.get_size() - CELL)
		var corner := Vector2i(CELL.x * (cell.x * sides + side), CELL.y * cell.y)
		page.blit_rect(shot, Rect2i(at, CELL), corner)
		# The label sits at the window's corner, so it is copied on top of the cell.
		page.blit_rect(shot, Rect2i(Vector2i.ZERO, Vector2i(CELL.x, 28)), corner)
		_show(false)


# The stand-in in the model's place, or the model back. The match view hid the
# stand-in's shapes; posing it again restores what its pose hides.
func _show(stand: bool) -> void:
	for i: int in 2:
		if _view.model(i) == null:
			continue
		_view.model(i).visible = not stand
		for shape: Node in _view.body(i).find_children("*", "GeometryInstance3D", true, false):
			(shape as GeometryInstance3D).visible = stand
