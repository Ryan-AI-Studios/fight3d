# Says for each named cut whether Itsuki's arms follow its planned turns:
# godot --headless --path godot --script res://tests/check_arms.gd -- --moves=A,B
# [--data=folder of the game's data] [--turns=folder of turns.gd and turns_more.gd]
extends SceneTree

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var said: Dictionary = {}
	for word: String in OS.get_cmdline_user_args():
		said[word.get_slice("=", 0)] = word.substr(word.find("=") + 1)
	Loader.home = said.get("--data", Loader.home)
	if said.has("--turns"):
		TurnPlan.read(said["--turns"])
	# Loaded here, after the folder is chosen.
	var strike: RefCounted = load("res://tests/strike_kit.gd").new()
	var checks: GDScript = load("res://tests/arm_checks.gd")
	var skeleton: Skeleton3D = load("res://tests/model_suite.gd")._skeleton()
	root.add_child(skeleton)
	await process_frame
	for name: String in String(said["--moves"]).split(","):
		var t := Check.new()
		t.suite = name
		checks.run(t, strike, [name], skeleton, name)
		print("Arms %s: %s" % ["ok" if t.failures == 0 else "fail", name])
	print("Arms checked")
	quit()
