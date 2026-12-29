# The eyes: how far and how fast they turn, when they rest, and what their
# shader is told. Every number here is made up for the test. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Gaze := preload("res://view/model/gaze.gd")


func run(t: Check) -> void:
	_eyes(t)
	_told(t)
	_square(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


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
	var before: Vector3 = gaze.now[0]
	gaze.look(skeleton, Vector3(-20.0, -30.0, 1.0), "neutral", 0.0, 1.0)
	t.ok(gaze.now[0].distance_to(before) > 0.5, "they do move")
	t.ok(gaze.now[0].distance_to(Vector3(-Gaze.UP_DOWN, Gaze.SIDE, 0.0)) <= Gaze.RATE + 0.001,
			"and not all at once")
	gaze.look(skeleton, Vector3(-20.0, -30.0, 1.0), "neutral", 0.0, 100.0)
	t.ok(gaze.now[0] == Vector3(Gaze.UP_DOWN, -Gaze.SIDE, 0.0) and gaze.now[1] == gaze.now[0],
			"to the other limits")
	var ahead: Vector3 = Vector3(0.03, 1.6, 5.0)
	gaze.look(skeleton, ahead, "neutral", 0.0, 200.0)
	t.ok(gaze.now[0].length() < 0.01, "straight ahead they rest")
	var aside := Vector3(20.0, 1.6, 1.0)
	for case: Array in [["pain", 0.0, 220.0], ["neutral", 1.0, 260.0]]:
		gaze.look(skeleton, aside, "neutral", 0.0, case[2])
		t.ok(gaze.now[0].y > 1.0, "they are turned before the case")
		gaze.look(skeleton, aside, case[0], case[1], case[2] + 20.0)
		t.ok(gaze.now[0] == Vector3.ZERO, "in pain or shut they follow nobody: %s" % case[0])
	gaze.look(skeleton, ahead, "dazed", 0.0, 400.0)
	t.ok(gaze.now[0] == Vector3(-2.0, 1.5, 0.0) and gaze.now[1] == Vector3.ZERO,
			"dazed turns them as the art says")
	var turned: Vector3 = gaze.now[0]
	gaze.look(skeleton, ahead, "neutral", 0.0, 399.0)
	t.ok(gaze.now[0] == turned, "one tick back they stay")
	# Too short a while to have turned there at their own pace.
	gaze.look(skeleton, ahead, "neutral", 0.0, 397.5)
	t.ok(gaze.now[0].length() < 0.01, "a jump back in time sets them at once")
	skeleton.free()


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


# The turns are written for a head and eyes that rest unturned.
func _square(t: Check) -> void:
	var skeleton: Skeleton3D = _head()
	t.ok(Gaze.square(skeleton), "these eyes rest unturned")
	skeleton.set_bone_rest(1, Transform3D(Basis(Vector3.UP, 0.2), Vector3.ZERO))
	t.ok(not Gaze.square(skeleton), "and it is seen when they do not")
	skeleton.free()
