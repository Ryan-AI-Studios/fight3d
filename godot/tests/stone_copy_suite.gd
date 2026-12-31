# The stone copy as drawn. With Shihou's finished art it is his model in stone:
# it starts in his pose, stands with its tail close, and breaks into rubble that
# stays above the floor. Without it, the stand-in in grey. Either seat.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Echoes := preload("res://tests/echo_kit.gd")
const EchoShow := preload("res://view/energy/echo_show.gd")
const StoneCopy := preload("res://view/monkey/stone_copy.gd")
const StoneRubble := preload("res://view/monkey/stone_rubble.gd")
const ModelFighter := preload("res://view/model/model_fighter.gd")
const Art := preload("res://view/model/art.gd")
const Units := preload("res://view/units.gd")

## Meters: how near the staff's middle line a hand holds it, and how far from its
## own middle the tail lies at most.
const HOLDS: float = 0.12
const CLOSE: float = 0.7
## The tick's end, as far back as a picture is drawn.
const BACK: float = -1.0


func run(t: Check) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art, so the copy of the finished model is not checked")
	for place: int in 2:
		var s := Echoes.new("itsuki", place)
		var show := EchoShow.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(show)
		s.apart(Echoes.NEAR)
		var model: ModelFighter = _model(s, show)
		var models: Array = [null, null]
		models[s.who] = model
		if model != null:
			_loads(t, s, show, models)
		_stand(s, 1)
		show.draw(s.k.state, s.k.rules, BACK, models)
		if model == null:
			_stand_in(t, s, show, models)
		else:
			_statue(t, s, show, model, models)
		show.queue_free()
	_mirror(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


# His finished model, posed some way into a move, or null without the art.
func _model(s: Echoes, show: Node3D) -> ModelFighter:
	var art: Dictionary = Art.manifest("shihou")
	if art.is_empty():
		return null
	var model := ModelFighter.new()
	show.add_child(model)
	model.build(art, float(s.k.rules.fighters[s.who].height) / Units.METER, Color.WHITE, s.who)
	model.skeleton.set_bone_pose_rotation(model.skeleton.find_bone("Head"),
			Quaternion(Vector3.UP, 0.7))
	return model


# Two alike: the line tells whose copy it is.
func _mirror(t: Check) -> void:
	var s := Echoes.new("shihou")
	var show := EchoShow.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(show)
	var models: Array = [_model(s, show), _model(s, show)]
	if models[0] != null:
		show.make_ready(s.k.rules, models, Vector3.ZERO)
		var colors: Array = [StoneCopy.JADE_LINE, StoneCopy.BONE_LINE]
		for seat: int in 2:
			var line: ShaderMaterial = show._models[seat]._lines[0]
			t.ok(line.get_shader_parameter("line") == colors[seat],
					"in a mirror match player %d's copy has its own line" % (seat + 1))
	show.queue_free()


# Built and drawn while the match loads, so that the first cast builds nothing.
func _loads(t: Check, s: Echoes, show: Node3D, models: Array) -> void:
	show.make_ready(s.k.rules, models, Vector3.ZERO)
	show.draw(s.k.state, s.k.rules, BACK, models)
	var made: Node3D = show._models[s.who]
	t.ok(made != null and made.visible and show._rubble[s.who].visible,
			"while loading, the copy and its rubble are up to be drawn")
	show.put_away()
	show.draw(s.k.state, s.k.rules, BACK, models)
	t.ok(not made.visible and not show._rubble[s.who].visible, "and then down again")


func _stand(s: Echoes, age: int) -> void:
	s.me().echo = age
	s.me().echo_x = s.me().x
	s.me().echo_z = s.me().z
	s.me().echo_facing = s.me().facing


func _stand_in(t: Check, s: Echoes, show: Node3D, models: Array) -> void:
	var body: Node3D = show._copies[s.who]
	t.ok(body.visible and show._models[s.who] == null, "without the art, the stand-in")
	s.me().echo = 0
	s.k.state.tick += 1
	show.draw(s.k.state, s.k.rules, BACK, models)
	t.ok(not body.visible, "which goes at once")


func _statue(t: Check, s: Echoes, show: Node3D, model: ModelFighter, models: Array) -> void:
	var copy: Node3D = show._models[s.who]
	t.ok(copy != null and copy.visible, "with the art, his model in stone")
	var off: float = 0.0
	for bone: int in copy.skeleton.get_bone_count():
		off = maxf(off, copy.skeleton.get_bone_pose_rotation(bone).angle_to(
				model.skeleton.get_bone_pose_rotation(bone)))
	t.ok(off < 0.05, "as it appears it is in his pose: %.2f rad" % off)
	_stand(s, 60)
	show.draw(s.k.state, s.k.rules, BACK, models)
	var head: int = copy.skeleton.find_bone("Head")
	t.ok(copy.skeleton.get_bone_pose_rotation(head).angle_to(
			model.skeleton.get_bone_pose_rotation(head)) > 0.1, "then it takes its stance")
	var far: float = 0.0
	for hand: String in ["LeftHand", "RightHand"]:
		var at: Vector3 = copy.skeleton.global_transform \
				* copy.skeleton.get_bone_global_pose(copy.skeleton.find_bone(hand)).origin
		var along: Vector3 = copy.staff.global_basis.y.normalized()
		far = maxf(far, (at - copy.staff.global_position).slide(along).length())
	t.ok(far < HOLDS, "both hands on the staff: %.2f m" % far)
	var out: float = 0.0
	for bone: int in copy.skeleton.get_bone_count():
		if copy.skeleton.get_bone_name(bone).begins_with("Tail"):
			var at: Vector3 = copy.skeleton.global_transform \
					* copy.skeleton.get_bone_global_pose(bone).origin
			out = maxf(out, Vector2(at.x - copy.global_position.x,
					at.z - copy.global_position.z).length())
	t.ok(out > 0.0 and out < CLOSE, "the tail lies close: %.2f m" % out)
	t.ok(copy._lines.size() > 0 and _line(copy) > 0.0, "a line round it, steady")
	var whole: int = copy.pieces().size()
	copy.staff.visible = false
	t.ok(copy.pieces().size() == whole - 4, "riding its staff it has none to break")
	copy.staff.visible = true
	_breaks(t, s, show, models)


func _breaks(t: Check, s: Echoes, show: Node3D, models: Array) -> void:
	var copy: Node3D = show._models[s.who]
	var standing: Dictionary = s.k.state.duplicate(true)
	s.me().echo = 0
	s.k.state.tick += 1
	show.draw(s.k.state, s.k.rules, BACK, models)
	var rubble: StoneRubble = show._rubble[s.who]
	show.draw(s.k.state, s.k.rules, 0.0, models)
	s.k.state.tick += 2
	show.draw(s.k.state, s.k.rules, 0.0, models)
	t.ok(_line(copy) < 0.8 * StoneCopy.LINE_STRENGTH, "the line goes out as it crumbles")
	s.k.state.tick -= 2
	t.ok(rubble != null and rubble.visible and rubble.get_child_count() > 20, "it breaks into pieces")
	var finite: bool = true
	var lowest: float = INF
	for age: int in int(StoneRubble.SINKS) + 1:
		show.draw(s.k.state, s.k.rules, BACK, models)
		for piece: Node3D in rubble.get_children():
			finite = finite and piece.transform.is_finite()
			if piece.visible and (piece as MeshInstance3D).mesh is ArrayMesh:
				lowest = minf(lowest, piece.position.y)
		s.k.state.tick += 1
	t.ok(finite, "every piece has a place, from the first picture on")
	t.ok(is_finite(lowest) and lowest > 0.0, "none goes under the floor before it sinks: %.3f" % lowest)
	show.draw(standing, s.k.rules, BACK, models)
	t.ok(copy.visible and not rubble.visible, "a rewind stands it up again")
	show.draw(s.k.state, s.k.rules, BACK, models)
	s.k.state.tick += int(StoneRubble.TICKS) + 1
	show.draw(s.k.state, s.k.rules, BACK, models)
	t.ok(not copy.visible and not rubble.visible, "and in the end nothing is left")


func _line(copy: Node3D) -> float:
	return (copy._lines[0] as ShaderMaterial).get_shader_parameter("strength")
