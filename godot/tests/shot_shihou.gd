# Strips of Shihou's stand-in attacking Itsuki's, one row a move, seven frames
# from gathering to recovering. --travel is nine
# frames of the moves in TRAVEL instead. --front looks at him from where the opponent
# stands. Not a suite. Needs a window.
# Run: Godot --path godot --script res://tests/shot_shihou.gd --
#      --out=folder --name=sheet [--moves=Lazy Swing,Pole Drop] [--front]
extends SceneTree

const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Units := preload("res://view/units.gd")
const MatchView := preload("res://view/match_view.gd")

const CELL := Vector2i(420, 340)
## With --travel: nine ticks of each move that carries the body; 0 is the last.
const TRAVEL: Dictionary = {
	"Shoulder Roll": [1, 5, 8, 11, 14, 17, 20, 22, 0],
	"Tumbling Swing": [1, 3, 5, 8, 11, 13, 16, 20, 0],
	"Vaulting Kick": [1, 7, 10, 14, 18, 22, 27, 36, 0],
	"Monkey Leap": [1, 8, 13, 18, 23, 27, 31, 34, 0],
	"Mountain Fall": [1, 10, 16, 22, 26, 29, 30, 32, 0],
	"Millwheel": [1, 6, 9, 12, 15, 18, 19, 20, 0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = "."
	var sheet: String = "shihou"
	var names: PackedStringArray = []
	var front: bool = OS.get_cmdline_user_args().has("--front")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
		elif arg.begins_with("--name="):
			sheet = arg.get_slice("=", 1)
		elif arg.begins_with("--moves="):
			names = arg.get_slice("=", 1).split(",", false)
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var travel: bool = OS.get_cmdline_user_args().has("--travel")
	if names.is_empty():
		names = PackedStringArray(TRAVEL.keys() if travel else rules.fighters[0].moves.keys())
	elif travel:
		names = PackedStringArray(Array(names).filter(func(name: String) -> bool: return TRAVEL.has(name)))
	if names.is_empty():
		print("none of those moves has a strip with --travel")
		quit(1)
		return
	DisplayServer.window_set_size(CELL)
	root.content_scale_size = CELL
	var camera: Camera3D = _stage()
	var label := Label.new()
	label.position = Vector2(8.0, 4.0)
	label.add_theme_font_size_override("font_size", 18)
	root.add_child(label)
	var bodies: Array[Node3D] = []
	for i: int in 2:
		var body: Node3D = Bodies.make(rules.fighters[i].name,
				float(rules.fighters[i].height) / Units.METER, i)
		root.add_child(body)
		bodies.append(body)
	bodies[1].visible = not front
	var page := Image.create_empty(CELL.x * (9 if travel else 7), CELL.y * names.size(), false, Image.FORMAT_RGBA8)
	for row: int in names.size():
		var move: Dictionary = rules.fighters[0].moves[names[row]]
		var start: int = move.start
		var end: int = start + int(move.live) - 1
		var far: int = int(move.reach) + 2000
		var frames: Array = [["gathering", maxi(start / 2, 1)], ["drawn back", maxi(start - 5, 1)],
				["swinging", maxi(start - 3, 1)], ["about to hit", maxi(start - 1, 1)], ["hit", start],
				["carried on", end + 4], ["recovering", end + int(move.rest) * 7 / 10]]
		if travel:
			frames = TRAVEL[names[row]].map(func(tick: int) -> Array:
				return ["at", tick if tick > 0 else int(move.total) - 1])
		for n: int in frames.size():
			label.text = "%s%s: %s, tick %d" % [names[row],
					" (%s)" % move.height if n == 0 else "", frames[n][0], frames[n][1]]
			_pose(bodies, rules, names[row], frames[n][1], far)
			if front:
				camera.position = Vector3(4.6, 1.5, 0.0)
				camera.look_at(Vector3(0.0, 0.85, 0.0))
			else:
				var middle: float = float(far) / Units.METER * 0.45
				var back: float = maxf(3.9, float(far) / Units.METER * 1.4)
				camera.position = Vector3(middle + back * 0.12, 1.45, back)
				camera.look_at(Vector3(middle, 0.9, 0.0))
			for i: int in 3:
				await process_frame
			var shot: Image = root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			shot.resize(CELL.x, CELL.y)
			page.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(n * CELL.x, row * CELL.y))
	page.save_png("%s/%s.png" % [out, sheet])
	print("saved %s/%s.png" % [out, sheet])
	quit()


func _stage() -> Camera3D:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.22, 0.23, 0.26)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.65, 0.65, 0.7)
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45.0, 25.0, 0.0)
	root.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 8.0)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.3, 0.3, 0.32)
	plane.material = paint
	floor_mesh.mesh = plane
	root.add_child(floor_mesh)
	var camera := Camera3D.new()
	camera.fov = 40.0
	root.add_child(camera)
	return camera


func _pose(bodies: Array[Node3D], rules: Dictionary, name: String, tick: int,
		distance: int) -> void:
	var state: Dictionary = Match.new_state(rules)
	state.fighters[0].x = 0
	state.fighters[1].x = distance
	state.fighters[0].z = 0
	state.fighters[1].z = 0
	state.fighters[0].facing = 0
	state.fighters[1].facing = int(Units.TURN) >> 1
	if name != "":
		var move: Dictionary = rules.fighters[0].moves[name]
		state.fighters[0].action = "attack"
		state.fighters[0].attack = name
		state.fighters[0].attack_tick = tick
		state.fighters[0].action_tick = tick
		if move.direction == "air":
			state.fighters[0].y = 6000
		# Posed at tick - 1 below, so lifted as the rules have him then.
		elif move.direction == "up" and tick - 1 >= int(rules.combat.up_off_ground_from) \
				and tick - 1 <= int(move.start) + int(move.live) - 1:
			state.fighters[0].y = rules.combat.up_height
	for i: int in [1, 0]:
		var fighter: Dictionary = state.fighters[i]
		var other: Dictionary = state.fighters[1 - i]
		var body: Node3D = bodies[i]
		body.position = Units.point(fighter.x, fighter.y, fighter.z)
		body.rotation.y = -Units.radians(fighter.facing)
		var chest: Vector3 = body.transform.affine_inverse() * (Units.point(other.x, other.y, other.z)
				+ Vector3.UP * MatchView.CHEST * float(rules.fighters[1 - i].height) / Units.METER)
		body.call("pose", fighter, rules, float(fighter.action_tick) - 1.0,
				float(fighter.attack_tick) - 1.0, {"chest": chest})
