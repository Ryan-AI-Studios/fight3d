# Runs every *_suite.gd in this folder. A suite has: func run(t) -> void, which
# may await.
extends SceneTree

const Check := preload("res://tests/check.gd")
const MatchView := preload("res://view/match_view.gd")
const FOLDER: String = "res://tests/"


func _initialize() -> void:
	_run()


func _run() -> void:
	# Suites may add nodes to the tree and wait for frames.
	await process_frame
	MatchView.models = false
	var t := Check.new()
	var names: PackedStringArray = DirAccess.get_files_at(FOLDER)
	names.sort()
	var suites: int = 0
	# [milliseconds, file name] for each suite run.
	var took: Array = []
	for file_name: String in names:
		if not file_name.ends_with("_suite.gd"):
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
	print("Checks: %d, failures: %d" % [t.checks, t.failures])
	quit(1 if t.failures > 0 else 0)
