# Judging from events written by hand, where a fight would rarely arrange them,
# and the progress file when something goes wrong with it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Suite := preload("res://tests/lessons_suite.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")
const Words := preload("res://modes/lessons/words.gd")
const Progress := preload("res://modes/lessons/progress.gd")

const FOLDER: String = "user://lessons_review_suite"


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules.duplicate(true)
	_combo_with_a_wrong_middle(t, rules)
	_late_follow_up(t, rules)
	_punish_once(t, rules)
	_strike_for_throw(t, rules)
	_second_hit_of_a_punish(t, rules)
	t.equal(Words.hint({"hints": {"new": "own"}}, "new"), "own", "a step may have its own result")
	t.equal(Words.hint({}, "new"), "", "and an unknown one says nothing")
	_progress(t)


# One tick: what happened, and the hits of the combo on the dummy by then.
static func _tick(tracker: Tracker, events: Array, hits: int = 0) -> String:
	return tracker.observe(events, {"fighters": [{"attack": ""}, {"combo_hits": hits}]}, 0)


static func _event(kind: String, who: int, move: String = "") -> Dictionary:
	return {"kind": kind, "who": who, "move": move, "strength": 0}


func _combo_with_a_wrong_middle(t: Check, rules: Dictionary) -> void:
	var step: Dictionary = Suite._step(t, "easy")
	var tracker := Tracker.new(step, rules)
	var said: Array = []
	var moves: Array = step.goal.moves.duplicate()
	moves[1] = "Straight Cut"
	for i: int in moves.size():
		said.append(_tick(tracker, [_event("hit", 0, moves[i])], i + 1))
	t.equal([said, tracker.done], [["", "wrong", "", ""], 0], "a wrong middle move passes nothing")


func _late_follow_up(t: Check, rules: Dictionary) -> void:
	var step: Dictionary = Suite._step(t, "air")
	var tracker := Tracker.new(step, rules)
	_tick(tracker, [_event("hit", 0, step.goal.moves[0])], 1)
	t.equal(_tick(tracker, [_event("swing", 0, "First Wind")]), "late",
			"swung as they land is late, not wrong")


func _punish_once(t: Check, rules: Dictionary) -> void:
	for failed: Dictionary in [_event("block", 0), _event("hit", 1)]:
		var tracker := Tracker.new(Suite._step(t, "punish"), rules)
		_tick(tracker, [_event("block", 1)])
		_tick(tracker, [failed])
		_tick(tracker, [_event("hit", 0, "First Wind")])
		t.equal(tracker.done, 0, "after a failed punish a later hit does not pass: " + failed.kind)


func _second_hit_of_a_punish(t: Check, rules: Dictionary) -> void:
	var tracker := Tracker.new(Suite._step(t, "punish"), rules)
	_tick(tracker, [_event("block", 1)])
	t.equal(_tick(tracker, [_event("hit", 0, "First Wind")], 1), "success", "a punish")
	t.equal(_tick(tracker, [_event("hit", 0, "Second Wind")], 2), "", "its second hit is no miss")


func _strike_for_throw(t: Check, rules: Dictionary) -> void:
	var tracker := Tracker.new(Suite._step(t, "escape"), rules)
	t.equal([_tick(tracker, [_event("swing", 0, "First Wind")]), tracker.came],
			["wrong", "First Wind"], "a strike is named, not called early")
	tracker.restart()
	t.equal(_tick(tracker, [_event("swing", 0, "Throw")]), "early", "a throw too soon is early")


func _progress(t: Check) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var at: String = Progress.path(FOLDER)
	for extra: String in ["", ".tmp", ".old"]:
		DirAccess.remove_absolute(at + extra)
	Progress.finish(FOLDER, "a/one")
	t.ok(not Progress.finish(FOLDER, "a/two", func(_path: String) -> FileAccess: return null),
			"a file that cannot be opened is not written over")
	t.equal(Progress.read(FOLDER).keys(), ["a/one"], "and keeps what it had")
	DirAccess.make_dir_absolute(at + ".tmp")
	t.ok(not Progress.finish(FOLDER, "a/two"), "a save that cannot be written says so")
	t.equal(Progress.read(FOLDER).keys(), ["a/one"], "and the old one is whole")
	DirAccess.remove_absolute(at + ".tmp")
	for i: int in 2:
		FileAccess.open(at, FileAccess.WRITE).store_string("broken %d" % i)
		t.ok(Progress.finish(FOLDER, "a/two"), "a broken file does not stop saving")
		t.equal(FileAccess.get_file_as_string(at + ".old"), "broken %d" % i, "and is set aside")
	t.equal(Progress.read(FOLDER).keys(), ["a/two"], "a new one is begun")
	DirAccess.rename_absolute(at, at + ".tmp")
	t.equal(Progress.read(FOLDER).keys(), ["a/two"], "a save cut off before its rename is read")
	Progress.finish(FOLDER, "a/three")
	t.equal(Progress.read(FOLDER).keys(), ["a/two", "a/three"], "and built on")
	DirAccess.rename_absolute(at, at + ".tmp")
	t.ok(not Progress.finish(FOLDER, "a/four", func(_path: String) -> FileAccess: return null),
			"with only the second file left")
	t.ok(FileAccess.file_exists(at), "it has taken the name before anything is written")
	for extra: String in ["", ".old"]:
		DirAccess.remove_absolute(at + extra)
