# Plays effects in the lab with a fixed time step and saves pictures. Not a
# suite. Run Godot in a window with --resolution 1920x1080, and pass:
# -- <folder> [style,style] [action,action]
extends SceneTree

const Lab := preload("res://view/effects/effects_lab.gd")
const Look := preload("res://view/effects/look.gd")

const STEP: float = 1.0 / 60.0
## Ticks (sixtieths of a second) after the action at which to take a picture.
const FRAMES: Dictionary = {
	"idle": [2], "swing": [15, 17, 19, 21, 24], "sweep": [16, 18, 20, 23], "light": [1, 3, 6], "heavy": [1, 4, 6, 8, 10, 14],
	"block": [1, 4, 8], "counter": [2, 4, 8, 13], "deflect": [2, 5, 11], "launch": [2, 6, 13],
	"knockdown": [4, 14, 28], "land": [4, 12], "charge": [12, 30, 44], "projectile": [4, 14],
	"beam": [20, 34, 37, 48, 66], "long_beam": [34, 36, 40, 43, 49], "aura": [14, 30], "ultimate": [2, 8, 20, 60], "worst": [30, 36, 39, 46],
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Usage: ... -- <folder> [styles] [actions]")
		quit(1)
		return
	var unknown: PackedStringArray = []
	if args.size() > 1:
		for style_name: String in args[1].split(","):
			if not Look.STYLE_NAMES.has(style_name):
				unknown.append("style '%s'" % style_name)
	if args.size() > 2:
		for action: String in args[2].split(","):
			if not FRAMES.has(action):
				unknown.append("action '%s'" % action)
	if not unknown.is_empty():
		printerr("Unknown " + ", ".join(unknown))
		quit(1)
		return
	_run(args)


func _run(args: PackedStringArray) -> void:
	var folder: String = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var lab := (load("res://view/effects/effects_lab.tscn") as PackedScene).instantiate() as Lab
	lab.automatic = false
	# A bordered window cannot be 1080 pixels tall on a 1080p desktop.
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
	var styles: PackedStringArray = args[1].split(",") if args.size() > 1 else Look.STYLE_NAMES
	var names: Array = Array(args[2].split(",")) if args.size() > 2 else FRAMES.keys()
	print("adapter %s, viewport %s" % [RenderingServer.get_video_adapter_name(), root.size])
	var unsaved: int = 0
	for style_name: String in styles:
		for action: String in names:
			lab.clear()
			lab.step(1.0)
			lab.set_style(Look.STYLE_NAMES.find(style_name))
			if action != "idle":
				lab.actions.run(action)
			var tick: int = 0
			for frame: int in FRAMES[action]:
				while tick < frame:
					lab.step(STEP)
					tick += 1
				await process_frame
				await RenderingServer.frame_post_draw
				var image: Image = root.get_texture().get_image()
				var path: String = folder.path_join("%s-%s-%02d.png" % [action, style_name, frame])
				if image == null or image.save_png(path) != OK:
					printerr("Could not save " + path)
					unsaved += 1
	print("Shots done, pictures not saved: %d" % unsaved)
	quit(1 if unsaved > 0 else 0)
