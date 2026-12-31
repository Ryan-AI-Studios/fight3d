# Blows that touch: on the tick it lands the striking part is on the other's skin,
# on the way in it is not in the head or the trunk, and a step across the edge of
# its range moves it no more than a little. The first two with the private art only.
#
# Every strike at near and edge from seat 1, and at the edge from seat 2. Before a
# pull request that touches reach, a carried blow or a striking pose, run the full
# set too: half reach, both seats everywhere, and the other walking away or in:
#   godot --headless --path godot -s res://tests/run.gd -- --reach-full
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/reach_kit.gd")
const Checks := preload("res://tests/reach_checks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]
const FEET: Array = ["RightFoot", "RightToes"]
const SOLES: Array = ["RightFoot", "RightToes", "LeftFoot", "LeftToes"]
## Off the floor, and the kick a few ticks into the jump.
const AIR: Array = [[InputWord.JUMP, 1], [0, 2], [InputWord.KICK, 1]]
## Who strikes, the move, what it strikes with, and what is pressed for it if it
## is not simply begun.
const CASES: Array = [
	["itsuki", "Heel", FEET, []],
	["itsuki", "Back Heel", FEET, []],
	["itsuki", "Flying Knee", ["knee"], []],
	["shihou", "Dive Kick", SOLES,
			[[InputWord.LEFT | InputWord.KICK, 1], [0, 29], [InputWord.KICK, 1]]],
	["itsuki", "First Wind", ["blade"], []],
	["itsuki", "Air Kick", FEET, AIR],
	["shihou", "Air Kick", FEET, AIR],
	["itsuki", "Slide", SOLES, []],
	["shihou", "Baseball Slide", SOLES, []],
	["itsuki", "Threshold", ["knee"], []],
	["shihou", "Knock Knock", ["knee"], []],
]
## At contact, in meters: the most short and inside near and at half reach, and
## short at the edge.
const SHORT: float = 0.035
const INSIDE: float = 0.045
const AT_EDGE: float = 0.105
## Agreed exceptions at the edge, by move and the one struck.
const FARTHER: Dictionary = {"Dive Kick itsuki": 0.115}
## Short near or at half reach, by move and the one struck: closing it takes the
## foot deeper into her head on the way in than is agreed. The close knees up
## close are as before this work.
const SHORTER: Dictionary = {"Back Heel shihou": 0.055, "Threshold shihou": 0.05,
		"Knock Knock itsuki": 0.07}
## Deeper in at contact than INSIDE, as before this work: the slide up close goes
## into the legs by 7.5 cm.
const DEEP_IN: Dictionary = {"Slide itsuki": 0.08}
## The most inside the head or trunk before the hit: from 6 to 2 ticks before,
## and the tick before.
const EARLY: float = 0.035
const LAST: float = 0.045
## Agreed exceptions, by move and the one struck: the deepest head or trunk.
const DEEPER: Dictionary = {"Back Heel shihou": 0.075, "Flying Knee shihou": 0.135,
		"First Wind shihou": 0.055, "Dive Kick shihou": 0.145,
		"Threshold shihou": 0.055}
## Single cases of the full set, each held at its own figure so that it cannot get
## worse unnoticed: who strikes, the move, the one struck, the seat, the place and
## what is looked at. In meters, with the figure before this work beside it. Only
## the air kick up close on her from seat 2 is worse than it was, on the way in.
const NAMED: Dictionary = {
	"itsuki Air Kick shihou 1 half short": 0.039, # before 0.203
	"itsuki Air Kick shihou 2 half short": 0.051, # before 0.210
	"itsuki Air Kick shihou 2 near way 1": 0.057, # before 0.047
	"shihou Air Kick itsuki 1 half short": 0.041, # before 0.167
	"shihou Air Kick itsuki 2 half short": 0.039, # before 0.166
	"shihou Air Kick shihou 1 half short": 0.050, # before 0.241
	"shihou Air Kick shihou 2 near short": 0.038, # before 0.148
	"shihou Air Kick shihou 2 half short": 0.064, # before 0.254
	"itsuki Slide shihou 1 half inside": 0.052, # before 0.050
	"itsuki Slide shihou 2 half inside": 0.052, # before 0.050
	"shihou Knock Knock itsuki 2 near inside": 0.078, # before 0.076
	"shihou Knock Knock itsuki 2 half inside": 0.078, # before 0.076
	"shihou Knock Knock shihou 2 near short": 0.045, # before 0.095
	"shihou Knock Knock shihou 2 half short": 0.045, # before 0.095
	"itsuki Threshold shihou 2 near short": 0.057, # before 0.055
	"itsuki Threshold shihou 2 half short": 0.057, # before 0.055
	"itsuki Threshold shihou 2 near way 1": 0.058, # before 0.056
	"itsuki Threshold shihou 2 half way 1": 0.058, # before 0.056
}
## The most a knee is locked straight at contact, in degrees.
const KNEE: float = 166.0
## Past this from the line of his hips and head, in meters, nothing is looked at.
const FAR: float = 0.8


func run(t: Check) -> void:
	Checks.border(t, CASES)
	Checks.carry(t, CASES)
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.ok(true, "no private art, nothing to draw")
		return
	var full: bool = OS.get_cmdline_user_args().has("--reach-full")
	var models: bool = MatchView.models
	MatchView.models = true
	var kit := Kit.new()
	# Each pair of bodies is made once and posed for all of its cases.
	for first: String in NAMES:
		for second: String in NAMES:
			await kit.open([first, second])
			var pair: Array = [first, second]
			for seat: int in 2:
				for case: Array in CASES:
					if case[0] == pair[seat]:
						_strike(t, kit, case, pair[1 - seat], seat, full)
			if full:
				Checks.moving(t, kit, CASES, first, second)
			await kit.close()
	MatchView.models = models


func _strike(t: Check, kit: Kit, case: Array, other: String, seat: int, full: bool) -> void:
	var edge: float = kit.edge(seat, case[1], case[3])
	t.ok(edge > 0.8, "%s lands on %s" % [case[1], other])
	var places: Array = [["near", 0.8], ["edge", edge]]
	if full:
		places.insert(1, ["half", (0.8 + edge) * 0.5])
	elif seat == 1:
		places = [["edge", edge]]
	for where: Array in places:
		_one(t, kit, case, "%s's %s on %s from seat %d, %s at %.2f" % [case[0], case[1], other, seat + 1, where[0],
				where[1]],
				"%s %s %s %d %s" % [case[0], case[1], other, seat + 1, where[0]],
				other, seat, float(where[1]), where[0] == "edge")


func _one(t: Check, kit: Kit, case: Array, said: String, named: String, other: String, seat: int,
		apart: float, far: bool) -> void:
	var name: String = case[1]
	var key: String = "%s %s" % [name, other]
	var scene: Node = kit.scene
	kit.reset(apart)
	kit.begin(scene.session.state, seat, name, case[3])
	var start: int = int(scene.session.rules.fighters[seat].moves[name].start)
	var looked: Array[int] = []
	for i: int in Kit.TICKS:
		var events: Array = kit.tick(kit.words(case[3], i, seat))
		var fighter: Dictionary = scene.session.state.fighters[seat]
		if fighter.attack != name:
			continue
		var model: Node3D = scene.view.model(seat)
		var struck: Node3D = scene.view.model(1 - seat)
		var before: int = int(fighter.attack_tick) - start
		if Kit.hit(events, seat):
			var off: float = kit.gap(kit.strikers(model, case[2]), struck, Kit.BODY)
			var most: float = float(FARTHER.get(key, AT_EDGE)) if far else float(SHORTER.get(key, SHORT))
			most = float(NAMED.get(named + " short", most))
			var inside: float = float(NAMED.get(named + " inside", DEEP_IN.get(key, INSIDE)))
			t.ok(off <= most and off >= -inside, "%s: %.1f cm from the skin" % [said, off * 100.0])
			if case[2] == FEET and case[3].is_empty():
				t.ok(kit.knee(model) <= KNEE, "%s: the knee at %.0f degrees" % [said, kit.knee(model)])
			return
		if before < -6 or before > -1 or looked.has(before):
			continue
		looked.append(before)
		var parts: Array = case[2]
		if parts == FEET:
			parts = FEET + ["RightLowerLeg"]
		elif parts == ["knee"]:
			parts = ["RightLowerLeg", "RightUpperLeg"]
		elif parts.size() == 4:
			parts = parts + ["RightLowerLeg", "LeftLowerLeg"]
		var points: Array[Vector3] = kit.strikers(model, parts)
		if _far(points, kit, struck):
			continue
		var deep: float = kit.gap(points, struck, Kit.HEAD + Kit.TRUNK)
		var allowed: float = float(DEEPER.get(key, LAST if before == -1 else EARLY))
		allowed = float(NAMED.get("%s way %d" % [named, -before], allowed))
		t.ok(deep >= -allowed, "%s: %.1f cm into him %d ticks before" % [said, -deep * 100.0, -before])
	t.ok(false, said + " never landed")


# Whether the points are so far from him that none can be in his head or trunk.
func _far(points: Array[Vector3], kit: Kit, struck: Node3D) -> bool:
	var middle := Vector3.ZERO
	for p: Vector3 in points:
		middle += p / points.size()
	var closest: Vector3 = Geometry3D.get_closest_point_to_segment(middle, kit.bone(struck, "Hips"),
			kit.bone(struck, "Head"))
	return middle.distance_to(closest) > FAR
