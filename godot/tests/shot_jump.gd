# Pictures of the top of each version of the jump, by the match's own camera.
# Not a suite. Run Godot windowed and pass: -- <folder for the pictures>
extends SceneTree

const InputWord := preload("res://sim/input_word.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder for the pictures>")
		quit(1)
		return
	_run(args[0])


func _run(folder: String) -> void:
	await process_frame
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var failures: int = 0
	for version: int in 3:
		var movement: Dictionary = scene.session.rules.movement
		var second: bool = int(movement.second_jump_peak) > 0
		var best: int = 0
		var top: Image
		scene.step([InputWord.JUMP, 0])
		for tick: int in 100:
			scene.step([InputWord.JUMP if second and tick == 20 else 0, 0])
			var y: int = scene.session.state.fighters[0].y
			if y <= best:
				continue
			best = y
			scene._older = scene.session.state.duplicate(true)
			for i: int in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			top = root.get_texture().get_image()
		var name: String = "jump-%s" % "abc"[version]
		var error: Error = top.save_png(folder.path_join(name + ".png"))
		failures += int(error != OK)
		print("saved %s at %.2f m: %s" % [name, best / 10000.0, error_string(error)])
		scene.next_jump()
	print("Shot failures: %d" % failures)
	quit(1 if failures > 0 else 0)
