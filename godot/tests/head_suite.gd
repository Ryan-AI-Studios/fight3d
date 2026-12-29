# A head that brings its own table of expressions, eye turns and hair limits:
# the lids of each side, when which face shows, how far eyes and locks turn. Every
# number here is made up for the test. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Team := preload("res://view/model/team.gd")
const Face := preload("res://view/model/face.gd")
const Gaze := preload("res://view/model/gaze.gd")
const Cloth := preload("res://view/model/cloth.gd")
const HairLimits := preload("res://view/model/hair_limits.gd")
const Art := preload("res://view/model/art.gd")

const TABLE: Dictionary = {
	"neutral": {"CornerL": 0.3},
	"wink": {"BlinkL": 1.0, "SquintL": 1.0, "BlinkR": 0.2, "SquintR": 0.4},
	"wide": {"BrowUpL": 1.3, "WideL": 1.1, "StretchL": -1.2},
	"blink": {"BlinkL": 1.0, "BlinkR": 1.0, "BrowUpL": 0.2},
	"smirk": {"CornerL": 1.0},
	"grin": {"CornerL": 1.2},
}
const LIMIT: Dictionary = {"in": 2.0, "out": 10.0, "back": 3.0, "front": 5.0}


func run(t: Check) -> void:
	_lids(t)
	_names(t)
	_moments(t)
	_eyes(t)
	_locks(t)
	_unlined(t)
	_told(t)
	_missing(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


static func _shown(name: String) -> Face:
	var face := Face.new([], null, 0.0, TABLE)
	# A tick at which player 1 does not blink.
	face.show(name, _open(0))
	return face


static func _open(player: int) -> float:
	var time: float = 0.0
	while Face.uneven_blink(time, player) > 0.0:
		time += 1.0
	return time


func _lids(t: Check) -> void:
	var out: Dictionary = _shown("wink").shapes(0.0)
	t.ok(out.BlinkL == 1.0 and out.SquintL == 1.0 and out.BlinkR == 0.2 and out.SquintR == 0.4,
			"a row is shown as the table has it while no blink is on")
	for shut: float in [0.1, 0.5, 0.9, 1.0]:
		out = _shown("wink").shapes(shut)
		t.ok(out.BlinkL == 1.0 and out.SquintL == 1.0, "a blink leaves a shut eye alone")
		t.ok(out.BlinkR == maxf(0.2, shut) and out.BlinkR + out.SquintR * 0.25 <= 1.0001,
				"and closes the other one without the lids crossing: %s" % shut)
	out = _shown("wide").shapes(0.0)
	t.ok(out.BrowUpL == 1.3 and out.WideL == 1.1 and out.StretchL == -1.2,
			"values below 0 and above 1 are kept")
	out = _shown("wide").shapes(1.0)
	t.ok(out.BlinkL == 1.0 and out.BlinkR == 1.0 and out.WideL == 0.0,
			"wide eyes shut all the same")
	var calm: Face = _shown("neutral")
	t.ok(calm.shapes(1.0).BrowUpL == 0.2 and calm.shapes(0.0).get("BrowUpL", 0.0) == 0.0,
			"the head's own blink may lift its brows")


func _names(t: Check) -> void:
	t.equal(_shown("shout").now.get("CornerL"), 0.3, "a name the table lacks shows its neutral")
	var bare := Face.new()
	t.ok(not bare.has_table(), "a head without a table keeps the game's own")
	bare.show("pain", 50.0)
	t.ok(bare.shapes(0.0).Blink == 0.8 and bare.shapes(0.0).Squint == 0.75,
			"with the same values as before")
	bare.show("shock", 100.0)
	t.ok(bare.shapes(0.0).Blink == 0.8, "and pain where a scene asks for shock")
	bare.show("serene", 150.0)
	var at_ease: Dictionary = bare.shapes(0.0)
	bare.show("neutral", 150.0)
	t.ok(at_ease == bare.shapes(0.0), "and its neutral where one asks for serene")
	var together: int = 0
	var starts: Array[float] = []
	for tick: int in 7200:
		var first: float = Face.uneven_blink(tick, 0)
		if first > 0.0 and Face.uneven_blink(tick, 1) > 0.0:
			together += 1
		if first > 0.0 and Face.uneven_blink(tick - 1, 0) == 0.0:
			starts.append(tick)
	t.equal(together, 0, "the two never blink at once")
	var gaps: Dictionary = {}
	for k: int in starts.size() - 1:
		gaps[starts[k + 1] - starts[k]] = true
	t.ok(starts.size() > 20 and gaps.size() > 5, "and each at uneven times")


static func _state(action: String, phase: String = "fight", other: String = "idle") -> Dictionary:
	return {"phase": phase, "winner": 0, "fighters": [{"action": action, "hit": 1},
			{"action": other, "hit": 0}]}


func _moments(t: Check) -> void:
	var jab: Dictionary = {"name": "Scratch", "start": 10, "live": 3, "damage": 30, "on_hit": "stagger"}
	t.equal(Face.moments(_state("guard"), 0, {}, 0.0, false)[0], "angry", "angry on guard")
	t.equal(Face.moments(_state("dazed"), 0, {}, 0.0, false)[0], "dazed", "dazed before a stroke")
	t.equal(Face.moments(_state("stagger"), 0, {}, 0.0, false)[0], "pain", "pain when hit")
	var won: Array[String] = Face.moments(_state("idle", "over"), 0, {}, 0.0, false)
	t.equal(_shown("neutral").first_of(won), "grin", "a head with a grin grins when it wins")
	t.equal(Face.new([], null, 0.0, {"smirk": {}}).first_of(won), "smirk", "one without smirks")
	t.equal(Face.moments(_state("idle", "over"), 1, {}, 0.0, false)[0], "neutral", "the other not")
	t.equal(Face.moments(_state("attack", "fight", "stagger"), 0, jab, 11.0, false)[0], "grin",
			"a grin when a mocking blow lands")
	t.equal(Face.moments(_state("attack", "fight", "blockstun"), 0, jab, 11.0, false)[0], "angry",
			"not when it is blocked")
	var cast: Dictionary = {"name": "Spat Pebble", "start": 10, "live": 3, "damage": 40,
			"on_hit": "stagger", "energy": 1}
	t.equal(Face.moments(_state("attack"), 0, cast, 11.0, false)[0], "shout", "Energy is shouted")
	t.equal(Face.moments(_state("idle"), 0, {}, 0.0, true)[0], "serene", "serene on the staff")
	t.equal(_shown("neutral").first_of(["serene", "wink"]), "wink",
			"the first the head has")
	t.equal(_shown("neutral").first_of(["serene"]), "neutral", "or its neutral")


# A head bone with an eye to each side, facing +z.
static func _head() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	for bone: Array in [["Head", -1, Vector3(0.0, 1.5, 0.0)], ["LeftEye", 0, Vector3(0.03, 0.1, 0.08)],
			["RightEye", 0, Vector3(-0.03, 0.1, 0.08)]]:
		var index: int = skeleton.add_bone(bone[0])
		skeleton.set_bone_parent(index, bone[1])
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, bone[2]))
		skeleton.set_bone_pose_position(index, bone[2])
	return skeleton


func _eyes(t: Check) -> void:
	var skeleton: Skeleton3D = _head()
	var gaze := Gaze.new()
	gaze.turns = {"dazed": {"LeftEye": [-2.0, 1.5, 0.0]}}
	gaze.look(skeleton, Vector3(20.0, 30.0, 1.0), "neutral", 0.0, 0.0)
	t.ok(gaze.now[0] == Vector3(-Gaze.UP_DOWN, Gaze.SIDE, 0.0), "the eyes turn only so far")
	gaze.look(skeleton, Vector3(-20.0, -30.0, 1.0), "neutral", 0.0, 1.0)
	t.ok(gaze.now[0].distance_to(Vector3(-Gaze.UP_DOWN, Gaze.SIDE, 0.0)) <= Gaze.RATE + 0.001,
			"and not all at once")
	gaze.look(skeleton, Vector3(-20.0, -30.0, 1.0), "neutral", 0.0, 100.0)
	t.ok(gaze.now[1] == Vector3(Gaze.UP_DOWN, -Gaze.SIDE, 0.0), "to the other limits")
	var ahead: Vector3 = Vector3(0.03, 1.6, 5.0)
	gaze.look(skeleton, ahead, "neutral", 0.0, 200.0)
	t.ok(gaze.now[0].length() < 0.01, "straight ahead they rest")
	for case: Array in [["pain", 0.0], ["neutral", 1.0]]:
		gaze.look(skeleton, Vector3(20.0, 1.6, 1.0), case[0], case[1], 300.0)
		t.ok(gaze.now[0] == Vector3.ZERO, "in pain or shut they follow nobody: %s" % case[0])
	gaze.look(skeleton, ahead, "dazed", 0.0, 400.0)
	t.ok(gaze.now[0] == Vector3(-2.0, 1.5, 0.0) and gaze.now[1] == Vector3.ZERO,
			"dazed turns them as the art says")
	gaze.look(skeleton, ahead, "neutral", 0.0, 10.0)
	t.ok(gaze.now[0].length() < 0.01, "a jump back in time sets them at once")
	skeleton.free()


static func _lock() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	for bone: Array in [["Hips", -1, Vector3(0.0, 1.0, 0.0)], ["Head", 0, Vector3(0.0, 0.5, 0.0)],
			["LeftFrontLock1", 1, Vector3(0.08, 0.2, 0.1)], ["LeftFrontLock2", 2, Vector3(0.0, -0.08, 0.0)],
			["LeftFrontLock3", 3, Vector3(0.0, -0.08, 0.0)]]:
		var index: int = skeleton.add_bone(bone[0])
		skeleton.set_bone_parent(index, bone[1])
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, bone[2]))
		skeleton.set_bone_pose_position(index, bone[2])
	return skeleton


# The angles of a direction from straight down: out to the left side, and forward.
static func _angles(way: Vector3) -> Vector2:
	return Vector2(rad_to_deg(atan2(way.x, -way.y)), rad_to_deg(atan2(way.z, -way.y)))


func _locks(t: Check) -> void:
	var rest := Vector3.DOWN
	for way: Vector3 in [Vector3(1.0, -1.0, 1.0), Vector3(-1.0, -1.0, -1.0), Vector3(0.0, 1.0, 0.2)]:
		var held: Vector2 = _angles(HairLimits.held(way.normalized(), rest, LIMIT, true))
		t.ok(held.x >= -2.01 and held.x <= 10.01 and held.y >= -3.01 and held.y <= 5.01,
				"a lock is held within its limits: %s" % held)
		var other: Vector3 = HairLimits.held((way * Vector3(-1.0, 1.0, 1.0)).normalized(), rest,
				LIMIT, false)
		t.ok(_angles(other * Vector3(-1.0, 1.0, 1.0)).distance_to(held) < 0.01, "mirrored on the right")
	# A lock that lies level, swept back, stays so and is held all the same.
	for level: Vector3 in [Vector3(0.7, 0.0, -0.7), Vector3(-0.6, 0.05, -0.8).normalized()]:
		level = level.normalized()
		t.ok(HairLimits.held(level, level, LIMIT, true).distance_to(level) < 0.001,
				"a level lock rests as modelled")
		for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			var thrown: Vector3 = Basis(axis, 1.2) * level
			var back: Vector3 = HairLimits.held(thrown, level, LIMIT, true)
			t.ok(rad_to_deg(back.angle_to(level)) <= 10.01, "and turns no further than it may")
	var skeleton: Skeleton3D = _lock()
	(Engine.get_main_loop() as SceneTree).root.add_child(skeleton)
	var cloth := Cloth.new(skeleton)
	cloth.limit({"LeftFrontLock": {"stiffness": 0.2, "bones": [LIMIT, LIMIT, LIMIT]}})
	t.equal(cloth.chains[0].held.size(), 3, "the limits go to the chain they name")
	var worst: float = 0.0
	# The head is thrown about, at 20 frames a second.
	for frame: int in 60:
		var turn := Vector3(0.9 * sin(frame * 0.7), 1.2 * sin(frame * 1.1), 0.8 * cos(frame * 0.9))
		skeleton.set_bone_pose_rotation(1, Quaternion.from_euler(turn))
		skeleton.global_position = Vector3(0.3 * sin(frame * 1.3), 0.0, 0.0)
		cloth.update(1.0 / 20.0, -5.0)
		for bone: int in [2, 3, 4]:
			var turned: Vector3 = skeleton.get_bone_pose_rotation(bone) * Vector3.DOWN
			var angles: Vector2 = _angles(turned)
			worst = maxf(worst, maxf(maxf(angles.x - 10.0, -2.0 - angles.x),
					maxf(angles.y - 5.0, -3.0 - angles.y)))
	t.ok(worst < 0.5, "no bone passes its limit while the head is thrown about: %.2f" % worst)
	skeleton.set_bone_pose_rotation(1, Quaternion.IDENTITY)
	skeleton.global_position = Vector3(3.0, 0.0, 0.0)
	cloth.update(1.0 / 20.0, -5.0)
	t.ok((skeleton.get_bone_pose_rotation(2) * Vector3.DOWN).distance_to(Vector3.DOWN) < 0.02,
			"a jump starts the lock again as modelled")
	skeleton.free()


# A mesh of hair cards has no line drawn round it, and keeps its mark.
func _unlined(t: Check) -> void:
	var fur := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"HeadFur": fur}, Color.RED, 0, false)
	var hair: ShaderMaterial = Team.unlined(lines, fur)
	Team.outline(lines, true)
	t.ok(hair != fur and hair.next_pass == lines[1][1], "hair is drawn with its own material")
	t.ok((hair.next_pass as ShaderMaterial).next_pass == null, "marked, with no line round it")
	t.ok((fur.next_pass as ShaderMaterial).next_pass != null, "and the rest keeps its line")


# Two alike share a shader but not a material: each is told its own eyes' turn.
func _told(t: Check) -> void:
	var shader := Shader.new()
	shader.code = "shader_type spatial; uniform vec3 eye_turn_left; uniform vec3 eye_turn_right;"
	var made: Array[ShaderMaterial] = []
	for aside: float in [1.0, -1.0]:
		var material := ShaderMaterial.new()
		material.shader = shader
		made.append(material)
		var skeleton: Skeleton3D = _head()
		var gaze := Gaze.new()
		gaze.paint(material)
		gaze.look(skeleton, Vector3(aside * 9.0, 1.6, 2.0), "neutral", 0.0, 0.0)
		t.ok(material.get_shader_parameter("eye_turn_left") == gaze.now[0]
				and material.get_shader_parameter("eye_turn_right") == gaze.now[1],
				"the eyes' material is told the turn of each")
		skeleton.free()
	t.ok((made[0].get_shader_parameter("eye_turn_left") as Vector3).y > 1.0
			and (made[1].get_shader_parameter("eye_turn_left") as Vector3).y < -1.0,
			"and the other of two alike keeps its own")
	var plain := ShaderMaterial.new()
	plain.shader = Shader.new()
	plain.shader.code = "shader_type spatial;"
	var skeleton: Skeleton3D = _head()
	var gaze := Gaze.new()
	gaze.paint(plain)
	gaze.look(skeleton, Vector3(9.0, 1.6, 2.0), "neutral", 0.0, 0.0)
	t.ok(plain.get_shader_parameter("eye_turn_left") == null, "one that does not ask is not told")
	skeleton.free()


func _missing(t: Check) -> void:
	var folder: String = "user://head_test/"
	DirAccess.make_dir_recursive_absolute(folder + "gone")
	var file: FileAccess = FileAccess.open(folder + "gone/fighter.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"parts": [{"file": "head.glb"}], "weapon": {"file": "a.glb"},
			"materials": {}}))
	file.close()
	t.ok(Art.manifest("gone", folder).is_empty(), "art with a missing head file is left alone")
