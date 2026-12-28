# What the finished model does at the edges: a tick drawn twice, a frame too
# short for the cloth to step, shapes far apart and art only half copied. No art
# is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const ModelSuite := preload("res://tests/model_suite.gd")
const Art := preload("res://view/model/art.gd")
const Cloth := preload("res://view/model/cloth.gd")
const Turns := preload("res://view/model/cloth_turns.gd")
const Face := preload("res://view/model/face.gd")
const Lying := preload("res://view/model/lying.gd")
const Team := preload("res://view/model/team.gd")

const FOLDER: String = "user://art_test/"


func run(t: Check) -> void:
	_lying(t)
	_cloth(t)
	_face(t)
	_hair(t)
	_art(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


func _lying(t: Check) -> void:
	var at := Transform3D.IDENTITY
	var joints: Dictionary = {"legs": [Vector3(0.0, 0.1, 0.0)], "ankles": [Vector3(0.8, 0.05, 0.0)],
			"knees": [Vector3(0.4, 0.1, 0.0)], "head": at, "trunk": at}
	var first: Dictionary = joints.duplicate(true)
	var again: Dictionary = joints.duplicate(true)
	Lying.ease_in(first, 1.0)
	Lying.ease_in(again, 1.0)
	t.ok(first.ankles[0] != joints.ankles[0], "the foot is drawn in")
	t.ok(first.ankles[0] == again.ankles[0] and joints.ankles[0] == Vector3(0.8, 0.05, 0.0),
			"a tick drawn twice draws the foot no further")


func _cloth(t: Check) -> void:
	var skeleton: Skeleton3D = ModelSuite._skeleton()
	(Engine.get_main_loop() as SceneTree).root.add_child(skeleton)
	var cloth := Cloth.new(skeleton)
	cloth.update(1.0 / 60.0, -1.0)
	skeleton.position.x = 0.2
	# Too little time for a step of its own, as on a fast screen.
	cloth.update(0.001, -1.0)
	var apart: float = 0.0
	for chain: Cloth.Chain in cloth.chains:
		var root: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(chain.bones[0]).origin
		apart = maxf(apart, chain.points[0].distance_to(root))
	t.ok(not cloth.chains.is_empty() and apart < 0.001, "the cloth's root moves with the body between its steps")
	t.ok((Turns.swing(Vector3.DOWN, Vector3.UP) * Vector3.DOWN).is_equal_approx(Vector3.UP),
			"a piece pointing exactly the wrong way is turned all the way round")
	var out: Vector3 = Turns.drooped(Vector3.UP, Cloth.DROOP)
	t.ok(is_equal_approx(out.y, -Cloth.DROOP) and out.is_normalized(), "nothing that hangs stands straight up")
	skeleton.free()


func _face(t: Check) -> void:
	var face := Face.new()
	face.show("pain", 10.0)
	face.show("dazed", 0.0)
	t.ok(is_equal_approx(face.now.Stretch, -0.4), "a fresh start changes the whole way at once")
	face.show("pain", 20.0)
	face.show("shout", 30.0)
	t.ok(is_equal_approx(face.now.Stretch, -0.35), "and so does a face not drawn for a while")


func _hair(t: Check) -> void:
	var hair := ShaderMaterial.new()
	var lines: Array[Array] = Team.dress({"Hair": hair}, Color.BLUE, 0, false)
	Team.outline(lines, true)
	t.ok(hair.next_pass != null and hair.next_pass.next_pass == null,
			"hair marks its pixels and has no line of its own")


func _art(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "zz")
	_write("zz/a.gdshader", "shader_type spatial;")
	var whole: Dictionary = {"parts": [{"file": "a.gdshader"}], "weapon": {"file": "a.gdshader"},
			"scabbard": {"file": "a.gdshader"},
			"materials": {"Cloth": {"shader": "a.gdshader", "textures": {"base_tex": "a.gdshader"}}}}
	_write("zz/fighter.json", JSON.stringify(whole))
	t.ok(not Art.manifest("zz", FOLDER).is_empty(), "complete art is taken")
	var bare: Dictionary = whole.duplicate(true)
	bare.erase("scabbard")
	_write("zz/fighter.json", JSON.stringify(bare))
	t.ok(not Art.manifest("zz", FOLDER).is_empty(), "a fighter with no scabbard needs none")
	bare.scabbard = {"file": "gone.glb"}
	_write("zz/fighter.json", JSON.stringify(bare))
	t.ok(Art.manifest("zz", FOLDER).is_empty(), "a scabbard that is named has to be there")
	whole.materials.Cloth.textures.base_tex = "gone.png"
	_write("zz/fighter.json", JSON.stringify(whole))
	t.ok(Art.manifest("zz", FOLDER).is_empty(), "a missing texture leaves the stand-in")
	for wrong: Array in [["parts", ["a.gdshader"]], ["materials", {"Cloth": "bad"}],
			["materials", {"Cloth": {"shader": "a.gdshader", "textures": null}}],
			["materials", {"Cloth": {"shader": 3}}],
			["weapon", {}]]:
		var broken: Dictionary = whole.duplicate(true)
		broken.materials.Cloth.textures.base_tex = "a.gdshader"
		broken[wrong[0]] = wrong[1]
		_write("zz/fighter.json", JSON.stringify(broken))
		t.ok(Art.manifest("zz", FOLDER).is_empty(), "a wrong %s leaves the stand-in" % wrong[0])
	whole.erase("materials")
	_write("zz/fighter.json", JSON.stringify(whole))
	t.ok(Art.manifest("zz", FOLDER).is_empty(), "and so does a description with a part left out")
	for file: String in ["zz/a.gdshader", "zz/fighter.json", "zz", ""]:
		DirAccess.remove_absolute(FOLDER + file)


func _write(file: String, text: String) -> void:
	var out := FileAccess.open(FOLDER + file, FileAccess.WRITE)
	out.store_string(text)
	out.close()
