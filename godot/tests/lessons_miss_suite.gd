# What is said about each way of missing, one miss for each.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Suite := preload("res://tests/lessons_suite.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")

# Step, what is done instead of its demonstration, the gap if it matters, and
# the one word expected, and how often: a dummy that attacks again is missed again.
const CASES: Array = [
	["cut", [["", 10], ["horizontal", 2], ["", 70]], 60000, "far", 1],
	["guard", [["", 400]], 0, "late", 3],
	["duck", [["guard", 400]], 0, "height", 3],
	["low", [["", 10], ["horizontal", 2], ["", 70]], 0, "wrong", 1],
	["avoid", [["", 200]], 0, "late", 1],
	["avoid", [["guard", 200]], 0, "wrong", 1],
	["punish", [["", 200]], 0, "late", 1],
	["escape", [["", 200]], 0, "late", 1],
	["escape", [["throw", 2], ["", 200]], 0, "early", 1],
	["deflect", [["", 200]], 0, "late", 1],
	["deflect", [["toward guard", 2], ["", 200]], 0, "early", 1],
	# One attempt pressed to its end is one miss, not one for every press.
	["easy", [["", 10], ["away vertical", 2], ["", 10], ["horizontal", 2], ["", 10],
			["horizontal", 2], ["", 10], ["vertical", 2], ["", 60]], 60000, "far", 1],
]


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules.duplicate(true)
	rules.combat.endless = 1
	for case: Array in CASES:
		var step: Dictionary = Suite._step(t, case[0])
		var tried: Dictionary = step.duplicate()
		tried.show = case[1]
		if int(case[2]) > 0:
			tried.gap = case[2]
		var tracker := Tracker.new(step, rules)
		var said: Array = Suite._play(tried, rules, tracker, Vector2i.ZERO)
		var expected: Array = []
		for i: int in int(case[4]):
			expected.append(case[3])
		t.equal(said, expected, "%s %s" % [case[0], case[1]])
