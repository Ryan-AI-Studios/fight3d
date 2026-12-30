# Runs every *_suite.gd in this folder. A suite has: func run(t) -> void, which
# may await. With -- --part=2/4 it runs the second of four shares of them, so that
# tools/verify.mjs can run the shares beside each other.
extends SceneTree

const Check := preload("res://tests/check.gd")
const MatchView := preload("res://view/match_view.gd")
const Loader := preload("res://data/loader.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const FOLDER: String = "res://tests/"


func _initialize() -> void:
	_run()


func _run() -> void:
	# Suites may add nodes to the tree and wait for frames.
	await process_frame
	MatchView.models = false
	# Exact numbers are the frozen copy's: balancing the game breaks no suite.
	Loader.home = "res://tests/frozen"
	TurnPlan.read(Loader.home)
	var t := Check.new()
	var names: PackedStringArray = DirAccess.get_files_at(FOLDER)
	names.sort()
	var share: PackedInt32Array = _share()
	if share.is_empty():
		print("--part needs a share such as 2/4")
		quit(1)
		return
	var found: int = 0
	var suites: int = 0
	# [milliseconds, file name] for each suite run.
	var took: Array = []
	for file_name: String in names:
		if not file_name.ends_with("_suite.gd"):
			continue
		found += 1
		if (found - 1) % share[1] != share[0] - 1:
			continue
		suites += 1
		t.suite = file_name
		var script := load(FOLDER + file_name) as GDScript
		if script == null or not script.can_instantiate():
			t.ok(false, "suite does not load")
			continue
		# Assigning any other base type would stop this function before it could quit.
		if not ClassDB.is_parent_class(script.get_instance_base_type(), "RefCounted"):
			t.ok(false, "suite must extend RefCounted")
			continue
		var before: int = t.checks
		var suite: RefCounted = script.new()
		var from: int = Time.get_ticks_msec()
		await suite.call("run", t)
		took.append([Time.get_ticks_msec() - from, file_name])
		t.ok(t.checks > before, "suite made no checks")
	t.suite = "runner"
	t.ok(suites > 0, "no suites found")
	took.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry: Array in took.slice(0, 5):
		print("Slow suite: %.0f s %s" % [entry[0] / 1000.0, entry[1]])
	print("Suites: %d of %d" % [suites, found])
	print("Checks: %d, failures: %d" % [t.checks, t.failures])
	quit(1 if t.failures > 0 else 0)


# Which share to run and of how many: 1 of 1 unless asked, empty if asked wrongly.
static func _share() -> PackedInt32Array:
	for word: String in OS.get_cmdline_user_args():
		if not word.begins_with("--part="):
			continue
		var said: PackedStringArray = word.trim_prefix("--part=").split("/")
		if said.size() != 2 or not said[0].is_valid_int() or not said[1].is_valid_int():
			return []
		var part: int = said[0].to_int()
		var parts: int = said[1].to_int()
		return [part, parts] if part >= 1 and part <= parts else []
	return [1, 1]
