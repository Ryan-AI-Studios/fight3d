# The checks of reach_suite.gd that draw no pose against a skin, and the ones with
# the other walking. Not a suite.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/reach_kit.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Units := preload("res://view/units.gd")
const ViewMoves := preload("res://view/view_moves.gd")
const ReachIn := preload("res://view/reach_in.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const MonkeyPerch := preload("res://view/monkey/monkey_perch.gd")

const NAMES: Array[String] = ["itsuki", "shihou"]
## For the strikes that are carried: the most the hips may move in a tick with the
## other standing or walking, each its own worst, by the one struck, and how late
## the other sets off. Before this work: 0.153, 0.151, and for First Wind 0.174
## and 0.306, the slides 0.27 and 0.196.
const PACE: Dictionary = {"Flying Knee itsuki": 0.155, "Flying Knee shihou": 0.155,
		"Dive Kick itsuki": 0.16, "Dive Kick shihou": 0.16,
		"First Wind itsuki": 0.175, "First Wind shihou": 0.31,
		"Slide itsuki": 0.275, "Slide shihou": 0.275, "Baseball Slide itsuki": 0.2,
		"Baseball Slide shihou": 0.2,
		"Threshold itsuki": 0.1, "Threshold shihou": 0.1, "Knock Knock itsuki": 0.121,
		"Knock Knock shihou": 0.121}
const LATE: int = 6
## reach_fresh_suite.gd: the most the hips are off, by strike, with the other
## standing and walking off, in meters. A match shows its view each tick once and
## in order, a rewind done inside the session, so none of this happens in one.
## It is of a view made part of the way through a blow, which does not have where
## the other stood: measured in cm, standing and walking, Heel 9.7 and 10.4, Back
## Heel 10.0 and 26.9, Flying Knee 11.3 and 18.7, Dive Kick 0.1 and 14.4, First
## Wind 1.3 and 16.1, Air Kick 9.6 and 20.6, the slides 9.4 and 21.0, the close
## knees 16.7 and 0.1. A view jumped back 8 ticks settles anew: 0.1 standing and
## at most 20.6 walking (Air Kick), no step over the strike's own worst.
const OFF: Dictionary = {"Heel": [0.105, 0.11], "Back Heel": [0.105, 0.275],
		"Flying Knee": [0.12, 0.19], "Dive Kick": [0.005, 0.15], "First Wind": [0.02, 0.17],
		"Air Kick": [0.1, 0.21], "Slide": [0.045, 0.12], "Baseball Slide": [0.1, 0.215],
		"Threshold": [0.17, 0.005], "Knock Knock": [0.175, 0.005]}
## The most the foot or the aim moves for 1 cm more between them, in meters.
const STEP: float = 0.06




# Aimed at one farther off a centimeter at a time, through the edge of the range
# and past it, nothing jumps.
static func border(t: Check, cases: Array) -> void:
	var rules: Dictionary = Loader.load_rules(NAMES).rules
	for case: Array in cases:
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
static func _aimed(move: Dictionary, height: float, chest: Vector3) -> Vector3:
	var time: float = float(move.start) - 1.0
	if move.kind != "kick" or move.name == "Baseball Slide":
		return AttackPose.contact(move, height, chest)
	if move.direction == "perch":
		var dive: Dictionary = MonkeyPerch.attack(move, time, height, chest, 0.0)
		return dive.feet[0]
	return AttackPose.at(move, time, height, {}, chest).feet[1]


static func moving(t: Check, kit: Kit, cases: Array, who: String, other: String) -> void:
	for case: Array in cases:
		if case[0] != who or not PACE.has(case[1] + " " + other):
			continue
		var edge: float = kit.edge(0, case[1], case[3])
		for apart: float in [(0.8 + edge) * 0.5, edge]:
			for walk: Array in [[0, 0], [InputWord.RIGHT, 0], [InputWord.RIGHT, LATE],
					[InputWord.LEFT, 0], [InputWord.LEFT, LATE]]:
				_walked(t, kit, case, other, "%s on %s at %.2f, %s from %d" % [case[1], other, apart,
						{0: "standing", InputWord.RIGHT: "leaving", InputWord.LEFT: "nearing"}[walk[0]],
						walk[1]], apart, walk)


# walk is the word the other holds, and how many ticks before the hit it starts;
# 0 for the whole blow.
static func _walked(t: Check, kit: Kit, case: Array, other: String, said: String, apart: float,
		walk: Array) -> void:
	var name: String = case[1]
	var scene: Node = kit.scene
	kit.reset(apart)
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
		var events: Array = kit.tick(input)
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
	t.ok(was != Vector3.INF and nearest < INF, said + ": the blow ran and was measured")
	t.ok(fastest <= float(PACE["%s %s" % [name, other]]), "%s: the hips move %.3f m in a tick" % [said, fastest])
	t.ok(landed or nearest > 0.0, "%s: a miss is drawn %.0f cm into him" % [said, -nearest * 100.0])
	print(said, " hit " if landed else " miss ", "pace %.3f gap %.1f" % [fastest, nearest * 100.0])


# What a blow is carried never grows because the other walks off after it began.
static func carry(t: Check, cases: Array) -> void:
	var rules: Dictionary = Loader.load_rules(NAMES).rules
	for case: Array in cases:
		if not PACE.has(case[1] + " itsuki"):
			continue
		var seat: int = NAMES.find(case[0])
		var move: Dictionary = _told(rules, seat, case[1])
		# A close knee travels no distance to carry.
		if move.has("close"):
			continue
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
		# The same blow again, first seen a tick late, takes nothing from the last.
		var again: Dictionary = move.duplicate()
		ReachIn.chest(memory, again, 2.0, Vector3(3.0, 1.2, 0.0))
		var far: float = 3.0 - float(move.travel) / Units.METER * (1.0 - 2.0 / start)
		t.ok(absf(float(again.lands_at) - far) < 0.001, "%s: a new blow is judged anew" % case[1])


static func _told(rules: Dictionary, seat: int, name: String) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var fighter: Dictionary = state.fighters[seat]
	Attacks.begin(fighter, state.fighters[1 - seat], name, true)
	return ReachIn.told(ViewMoves.for_body(Attacks.move_of(fighter, rules)), fighter, rules)
