# What is said about each way of missing, one miss for each.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Suite := preload("res://tests/lessons_suite.gd")
const Tracker := preload("res://modes/lessons/tracker.gd")

# Step, what is done instead of its demonstration, the gap if it matters, and
# the one word expected.
const CASES: Array = [
	["cut", [["", 10], ["horizontal", 2], ["", 70]], 60000, "far"],
	["guard", [["", 400]], 0, "late"],
	["duck", [["guard", 400]], 0, "height"],
	["low", [["", 10], ["horizontal", 2], ["", 70]], 0, "wrong"],
	["avoid", [["", 200]], 0, "late"],
	["avoid", [["guard", 200]], 0, "wrong"],
	["punish", [["", 200]], 0, "late"],
	["escape", [["", 200]], 0, "late"],
	["escape", [["throw", 2], ["", 200]], 0, "early"],
	["deflect", [["", 200]], 0, "late"],
	["deflect", [["toward guard", 2], ["", 200]], 0, "early"],
	# One attempt pressed to its end is one miss, not one for every press.
	["easy", [["", 10], ["away vertical", 2], ["", 10], ["horizontal", 2], ["", 10],
			["horizontal", 2], ["", 10], ["vertical", 2], ["", 60]], 60000, "far"],
]


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules.duplicate(true)
	rules.combat.endless = 1
	for case: Array in CASES:
		for step: Dictionary in Suite._steps():
			if step.id != case[0]:
				continue
			var tried: Dictionary = step.duplicate()
			tried.show = case[1]
			if int(case[2]) > 0:
				tried.gap = case[2]
			var tracker := Tracker.new(step, rules)
			var said: Array = Suite._play(tried, rules, tracker, Vector2i.ZERO)
			t.equal(said.slice(0, 1), [case[3]], "%s %s" % [case[0], case[1]])
			if case[0] == "easy":
				t.equal(said.size(), 1, "one attempt, one miss")
