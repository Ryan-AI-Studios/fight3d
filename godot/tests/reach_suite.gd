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
## For the strikes that are carried: the most the hips may move in a tick with the
## other standing or walking, each its own worst, by the one struck, and how late
## the other sets off. Before this work: 0.153, 0.151, and for First Wind 0.174
## and 0.306, the slides 0.27 and 0.196.
const PACE: Dictionary = {"Flying Knee itsuki": 0.155, "Flying Knee shihou": 0.155,
		"Dive Kick itsuki": 0.16, "Dive Kick shihou": 0.16,
		"First Wind itsuki": 0.175, "First Wind shihou": 0.31,
		"Slide itsuki": 0.275, "Slide shihou": 0.275, "Baseball Slide itsuki": 0.2,
		"Baseball Slide shihou": 0.2}
const LATE: int = 6
## The most the foot or the aim moves for 1 cm more between them, in meters.
const STEP: float = 0.06


func run(t: Check) -> void:
	_border(t)
	_carry(t)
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
	await _moving(t, kit)
	MatchView.models = models


# The other standing, walking away or walking in, from the start of the blow or
# late in it: the body keeps within its own pace, and a miss is not drawn touching.
func _moving(t: Check, kit: Kit) -> void:
	for case: Array in CASES:
		if not PACE.has(case[1] + " itsuki"):
			continue
		for other: String in NAMES:
			var names: Array = [case[0], other]
			await kit.open(names)
			var edge: float = kit.edge(0, case[1], case[3])
			await kit.close()
			for apart: float in [(0.8 + edge) * 0.5, edge]:
				for walk: Array in [[0, 0], [InputWord.RIGHT, 0], [InputWord.RIGHT, LATE],
						[InputWord.LEFT, 0], [InputWord.LEFT, LATE]]:
					await kit.open(names)
					await _walked(t, kit, case, other, "%s on %s at %.2f, %s from %d" % [case[1], other,
							apart, {0: "standing", InputWord.RIGHT: "leaving",
							InputWord.LEFT: "nearing"}[walk[0]], walk[1]], apart, walk)
					await kit.close()


# walk is the word the other holds, and how many ticks before the hit it starts;
# 0 for the whole blow.
func _walked(t: Check, kit: Kit, case: Array, other: String, said: String, apart: float,
		walk: Array) -> void:
	var name: String = case[1]
	var scene: Node = kit.scene
	scene.effects.clear()
	scene.session.state = kit.placed(apart)
	scene._older = scene.session.state.duplicate(true)
	for i: int in 30:
		await kit.tick()
	kit.begin(scene.session.state, 0, name, case[3])
	var move: Dictionary = scene.session.rules.fighters[0].moves[name]
	var from: int = 0 if walk[1] == 0 else int(move.start) - int(walk[1])
	var was: Vector3 = Vector3.INF
	var fastest: float = 0.0
	var nearest: float = INF
	var landed: bool = false
	for i: int in Kit.TICKS:
		var fighter: Dictionary = scene.session.state.fighters[0]
		var input: Array = kit.words(case[3], i, 0)
		if fighter.attack == name and int(fighter.attack_tick) >= from:
			input[1] = walk[0]
		var events: Array = await kit.tick(input)
		fighter = scene.session.state.fighters[0]
		if fighter.attack != name:
			if was != Vector3.INF:
				break
			continue
		var model: Node3D = scene.view.model(0)
		var hips: Vector3 = kit.bone(model, "Hips")
		if was != Vector3.INF:
			fastest = maxf(fastest, hips.distance_to(was))
		was = hips
		var past: int = int(fighter.attack_tick) - int(move.start)
		if not landed and (Kit.hit(events, 0) or past >= 0 and past < int(move.live)):
			landed = Kit.hit(events, 0)
			var off: float = kit.gap(kit.strikers(model, case[2]), scene.view.model(1), Kit.BODY)
			nearest = minf(nearest, off)
	t.ok(fastest <= float(PACE["%s %s" % [name, other]]), "%s: the hips move %.3f m in a tick" % [said, fastest])
	t.ok(landed or nearest > 0.0, "%s: a miss is drawn %.0f cm into him" % [said, -nearest * 100.0])
	print(said, " hit " if landed else " miss ", "pace %.3f gap %.1f" % [fastest, nearest * 100.0])


# What a blow is carried never grows because the other walks off after it began.
func _carry(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(NAMES).rules
	for case: Array in CASES:
		if not PACE.has(case[1] + " itsuki"):
			continue
		var seat: int = NAMES.find(case[0])
		var move: Dictionary = _told(rules, seat, case[1])
		var start: float = float(move.start) - 1.0
		var memory: Dictionary = {}
		var first: float = -INF
		var most: float = -INF
		for i: int in int(start):
			# Walking off at the pace of a run, a tick at a time.
			var seen := Vector3(1.5 + float(move.travel) / Units.METER * (1.0 - i / start)
					+ 0.05 * i, 1.2, 0.0)
			var told: Dictionary = move.duplicate()
			var chest: Vector3 = ReachIn.chest(memory, told, float(i), seen)
			var aimed: float = ReachIn.cut(told, chest) if move.kind != "kick" \
					else ReachIn.then(told, chest, float(i), start).x
			if i <= 1:
				first = maxf(first, aimed)
			most = maxf(most, aimed)
		t.ok(most <= first + 0.001, "%s: carried %.2f m at first, %.2f m later" % [case[1], first, most])


func _told(rules: Dictionary, seat: int, name: String) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var fighter: Dictionary = state.fighters[seat]
	Attacks.begin(fighter, state.fighters[1 - seat], name, true)
	return ReachIn.told(ViewMoves.for_body(Attacks.move_of(fighter, rules)), fighter, rules)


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
		var move: Dictionary = _told(rules, seat, case[1])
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
	if move.kind != "kick" or move.name == "Baseball Slide":
		return AttackPose.contact(move, height, chest)
	if move.direction == "perch":
		var dive: Dictionary = MonkeyPerch.attack(move, time, height, chest, 0.0)
		return dive.feet[0]
	return AttackPose.at(move, time, height, {}, chest).feet[1]
