# Blows that touch: on the tick it lands the striking part is on the other's skin,
# on the way in it is not in the head or the trunk, and a step across the edge of
# its range moves it no more than a little. The first two with the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/reach_kit.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const ReachIn := preload("res://view/reach_in.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const MonkeyPerch := preload("res://view/monkey/monkey_perch.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]
const FEET: Array = ["RightFoot", "RightToes"]
## Who strikes, the move, what it strikes with, and what is pressed for it if it
## is not simply begun.
const CASES: Array = [
	["itsuki", "Heel", FEET, []],
	["itsuki", "Back Heel", FEET, []],
	["itsuki", "Flying Knee", ["knee"], []],
	["shihou", "Dive Kick", ["RightFoot", "RightToes", "LeftFoot", "LeftToes"],
			[[InputWord.LEFT | InputWord.KICK, 1], [0, 29], [InputWord.KICK, 1]]],
	["itsuki", "First Wind", ["blade"], []],
]
## At contact, in meters: the most short and inside near and at half reach, and
## short at the edge.
const SHORT: float = 0.035
const INSIDE: float = 0.045
const AT_EDGE: float = 0.105
## Agreed exceptions at the edge, by move and the one struck.
const FARTHER: Dictionary = {"Dive Kick itsuki": 0.115}
## Short near or at half reach, by move and the one struck: closing it takes the
## foot deeper into her head on the way in than is agreed.
const SHORTER: Dictionary = {"Back Heel shihou": 0.055}
## The most inside the head or trunk before the hit: from 6 to 2 ticks before,
## and the tick before.
const EARLY: float = 0.035
const LAST: float = 0.045
## Agreed exceptions, by move and the one struck: the deepest head or trunk.
const DEEPER: Dictionary = {"Back Heel shihou": 0.075, "Flying Knee shihou": 0.135,
		"First Wind shihou": 0.055, "Dive Kick shihou": 0.145}
## The most a knee is locked straight at contact, in degrees.
const KNEE: float = 166.0
## The most the foot or the aim moves for 1 cm more between them, in meters.
const STEP: float = 0.06


func run(t: Check) -> void:
	_border(t)
	if Art.manifest("itsuki").is_empty() or Art.manifest("shihou").is_empty():
		t.ok(true, "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var kit := Kit.new()
	for case: Array in CASES:
		for other: String in NAMES:
			for seat: int in 2:
				await _strike(t, kit, case, other, seat)
	MatchView.models = models


func _strike(t: Check, kit: Kit, case: Array, other: String, seat: int) -> void:
	var names: Array = [case[0], other] if seat == 0 else [other, case[0]]
	await kit.open(names)
	var edge: float = kit.edge(seat, case[1], case[3])
	await kit.close()
	t.ok(edge > 0.8, "%s lands on %s" % [case[1], other])
	for where: Array in [["near", 0.8], ["half", (0.8 + edge) * 0.5], ["edge", edge]]:
		await kit.open(names)
		await _one(t, kit, case, "%s on %s from seat %d, %s" % [case[1], other, seat + 1, where[0]],
				other, seat, float(where[1]), where[0] == "edge")
		await kit.close()


func _one(t: Check, kit: Kit, case: Array, said: String, other: String, seat: int, apart: float,
		far: bool) -> void:
	var name: String = case[1]
	var key: String = "%s %s" % [name, other]
	var scene: Node = kit.scene
	scene.effects.clear()
	scene.session.state = kit.placed(apart)
	scene._older = scene.session.state.duplicate(true)
	for i: int in 30:
		await kit.tick()
	kit.begin(scene.session.state, seat, name, case[3])
	var start: int = int(scene.session.rules.fighters[seat].moves[name].start)
	var looked: Array[int] = []
	for i: int in Kit.TICKS:
		var events: Array = await kit.tick(kit.words(case[3], i, seat))
		var fighter: Dictionary = scene.session.state.fighters[seat]
		if fighter.attack != name:
			continue
		var model: Node3D = scene.view.model(seat)
		var struck: Node3D = scene.view.model(1 - seat)
		var before: int = int(fighter.attack_tick) - start
		if Kit.hit(events, seat):
			var off: float = kit.gap(kit.strikers(model, case[2]), struck, Kit.BODY)
			var most: float = float(FARTHER.get(key, AT_EDGE)) if far else float(SHORTER.get(key, SHORT))
			t.ok(off <= most and off >= -INSIDE, "%s: %.0f cm from the skin" % [said, off * 100.0])
			if case[2] == FEET:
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
		var deep: float = minf(kit.gap(points, struck, Kit.HEAD), kit.gap(points, struck, Kit.TRUNK))
		var allowed: float = float(DEEPER.get(key, LAST if before == -1 else EARLY))
		t.ok(deep >= -allowed, "%s: %.0f cm into him %d ticks before" % [said, -deep * 100.0, -before])
	t.ok(false, said + " never landed")


# Aimed at one farther off a centimeter at a time, through the edge of the range
# and past it, nothing jumps.
func _border(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(NAMES).rules
	for case: Array in CASES:
		var seat: int = NAMES.find(case[0])
		var state: Dictionary = Match.new_state(rules)
		var fighter: Dictionary = state.fighters[seat]
		Attacks.begin(fighter, state.fighters[1 - seat], case[1], true)
		var move: Dictionary = ReachIn.told(ViewMoves.for_body(Attacks.move_of(fighter, rules)),
				fighter, rules)
		var height: float = float(rules.fighters[seat].height) / Units.METER
		var high: float = float(rules.fighters[1 - seat].height) / Units.METER * 0.72
		var was: Vector3 = Vector3.INF
		var most: float = 0.0
		var apart: float = 0.8
		while apart < float(move.reach) / Units.METER + 1.0:
			var at: Vector3 = _aimed(move, height, Vector3(apart, high, 0.0))
			if was != Vector3.INF:
				most = maxf(most, at.distance_to(was))
			was = at
			apart += 0.01
		t.ok(most <= STEP, "%s: 1 cm farther moves it %.0f cm" % [case[1], most * 100.0])


# Where the striking part is sent on the tick the move lands.
func _aimed(move: Dictionary, height: float, chest: Vector3) -> Vector3:
	var time: float = float(move.start) - 1.0
	if move.kind != "kick":
		return AttackPose.contact(move, height, chest)
	if move.direction == "perch":
		var dive: Dictionary = MonkeyPerch.attack(move, time, height, chest, 0.0)
		return dive.feet[0]
	return AttackPose.at(move, time, height, {}, chest).feet[1]
