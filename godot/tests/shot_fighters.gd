# Pictures of the fighter shaders up close: the stand-ins in each style, a large
# flat face under a grazing sun with painted line thickness, and a bent skinned
# tube. Not a suite. Run like shot_effects.gd and pass: -- <folder>
extends SceneTree

const Lab := preload("res://view/effects/effects_lab.gd")
const FighterPaint := preload("res://view/effects/fighter_paint.gd")
const Look := preload("res://view/effects/look.gd")


var _unsaved: int = 0


func _save(image: Image, path: String) -> void:
	if image == null or image.save_png(path) != OK:
		printerr("Could not save " + path)
		_unsaved += 1


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder>")
		quit(1)
		return
	_run(args[0])


## A panel facing the camera. Its vertex alpha, and so its line, grows to the right.
func _panel(width: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	box.size = Vector3(width, height, 0.12)
	box.subdivide_width = 24
	box.subdivide_height = 24
	var arrays: Array = box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
		var at: Vector3 = points[index]
		tool.set_color(Color(1.0, 1.0, 1.0, clampf(at.x / width + 0.5, 0.05, 1.0)))
		# A gentle bulge in the normals, as on a cheek.
		tool.set_normal((normals[index] + Vector3(at.x, at.y, 0.0) * 0.7).normalized())
		tool.set_uv(uvs[index])
		tool.add_vertex(at)
	return tool.commit()


## A tube skinned to two bones, bent at the middle.
func _skinned(material: Material) -> Node3D:
	var skeleton := Skeleton3D.new()
	skeleton.add_bone("low")
	skeleton.add_bone("high")
	skeleton.set_bone_parent(1, 0)
	skeleton.set_bone_rest(1, Transform3D(Basis(), Vector3(0.0, 0.7, 0.0)))
	skeleton.reset_bone_poses()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.14
	capsule.height = 1.4
	capsule.rings = 24
	var arrays: Array = capsule.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i: int in points.size():
		points[i].y += 0.7
		var high: float = clampf((points[i].y - 0.55) / 0.3, 0.0, 1.0)
		bones.append_array([0, 1, 0, 0])
		weights.append_array([1.0 - high, high, 0.0, 0.0])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = material
	skeleton.add_child(body)
	body.skin = skeleton.create_skin_from_rest_transforms()
	body.skeleton = NodePath("..")
	skeleton.set_bone_pose_rotation(1, Quaternion(Vector3.BACK, 1.1))
	return skeleton


## With no effect playing, turning glow off must not change the picture: fighters,
## floor and sky stay under the glow threshold in every style.
## Returns how many of the four comparisons came out wrong.
func _glow_check(lab: Lab, folder: String) -> int:
	var wrong: int = 0
	# The fourth pass plays a hit, to prove the comparison can see a glow.
	for round_index: int in 4:
		var style: int = round_index % 3
		lab.set_style(style)
		lab.step(1.0 / 60.0)
		# Marked energy areas are meant to glow once lit, so they are off here.
		for fighter: Node in lab.fighters:
			fighter.call("set_energy", 0.0)
		if round_index == 3:
			lab.actions.run("heavy")
			lab.step(0.05)
		var pictures: Array[Image] = []
		for on: bool in [true, false]:
			lab.arena.environment.glow_enabled = on
			for i: int in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			pictures.append(root.get_texture().get_image())
		lab.arena.environment.glow_enabled = true
		if pictures.has(null):
			print("FAIL glow check, no picture to compare")
			wrong += 1
			continue
		var a: PackedByteArray = pictures[0].get_data()
		var b: PackedByteArray = pictures[1].get_data()
		var changed: int = 0
		var most: int = 0
		for i: int in a.size():
			var difference: int = absi(a[i] - b[i])
			changed += 1 if difference > 2 else 0
			most = maxi(most, difference)
		var what: String = "control with a hit" if round_index == 3 else "idle " + Look.STYLE_NAMES[style]
		print("glow check, %s: %d channel values differ by more than 2, largest %d" % [what, changed, most])
		# Idle must not differ; the control must, or the check sees nothing.
		if (changed > 0) != (round_index == 3):
			print("FAIL glow check, " + what)
			wrong += 1
		if round_index < 3:
			_save(pictures[0], folder.path_join("idle-%s.png" % Look.STYLE_NAMES[style]))
	return wrong


func _run(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var lab := (load("res://view/effects/effects_lab.tscn") as PackedScene).instantiate() as Lab
	lab.automatic = false
	root.borderless = true
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	# Resizing can pull the window back on screen; keep it out of the owner's way.
	DisplayServer.window_set_position(Vector2i(-4000, -4000))
	root.add_child(lab)
	current_scene = lab
	while not lab.warmed:
		await process_frame
	var panel := MeshInstance3D.new()
	panel.mesh = _panel(0.9, 1.1)
	panel.position = Vector3(2.35, 1.2, 0.0)
	panel.rotation.y = -0.5
	lab.add_child(panel)
	var tube: Node3D = null
	for style: int in 3:
		lab.clear()
		lab.set_style(style)
		lab.step(1.0 / 60.0)
		var paint: ShaderMaterial = FighterPaint.make(style, FighterPaint.solid(Color(0.86, 0.72, 0.6)),
				FighterPaint.packed(0.3, 0.0), Look.SIGNATURES[style])
		panel.material_override = paint
		if tube != null:
			tube.queue_free()
		tube = _skinned(paint)
		tube.position = Vector3(-2.3, 0.2, 0.3)
		lab.add_child(tube)
		lab.camera.position = Vector3(0.0, 1.55, 6.0)
		lab.camera.look_at(Vector3(0.0, 1.0, 0.0))
		for i: int in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		_save(root.get_texture().get_image(), folder.path_join("fighters-%s.png" % Look.STYLE_NAMES[style]))
	panel.queue_free()
	tube.queue_free()
	var wrong: int = await _glow_check(lab, folder)
	print("Shots done, glow check failures: %d, pictures not saved: %d" % [wrong, _unsaved])
	quit(1 if wrong > 0 or _unsaved > 0 else 0)
