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
		"Baseball Slide shihou": 0.2}
## Against one walking away, where what is carried follows him: it is not
## remembered, so that a fresh view draws it the same.
const AWAY: Dictionary = {"Flying Knee": 0.17, "Dive Kick": 0.185}
const LATE: int = 6
## The blows looked at by fresh(): who, the move and what is pressed for it.
## First Wind is left out: its step is remembered, as it was before this work.
const FRESH: Array = [["itsuki", "Flying Knee", []], ["shihou", "Air Kick",
		[[InputWord.JUMP, 1], [0, 2], [InputWord.KICK, 1]]]]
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
	var allowed: float = float(PACE["%s %s" % [name, other]])
	if walk[0] == InputWord.RIGHT:
		allowed = float(AWAY.get(name, allowed))
	t.ok(fastest <= allowed, "%s: the hips move %.3f m in a tick" % [said, fastest])
	t.ok(landed or nearest > 0.0, "%s: a miss is drawn %.0f cm into him" % [said, -nearest * 100.0])
	print(said, " hit " if landed else " miss ", "pace %.3f gap %.1f" % [fastest, nearest * 100.0])


# Drawn at a tick by bodies that saw nothing before it, the hips are where the
# ones that saw the whole blow have them; the blow after it too. The one struck
# walks off, so that anything remembered of him would show.
static func fresh(t: Check) -> void:
	for blow: Array in FRESH:
		var seat: int = NAMES.find(blow[0])
		var played := Kit.new()
		await played.open(NAMES)
		var move: Dictionary = played.scene.session.rules.fighters[seat].moves[blow[1]]
		var apart: float = (0.8 + played.edge(seat, blow[1], blow[2])) * 0.5
		var away: int = InputWord.RIGHT if seat == 0 else InputWord.LEFT
		for turn: int in 2:
			if turn == 0:
				played.reset(apart)
			else:
				# Stood apart again, the bodies not told.
				var state: Dictionary = played.placed(apart)
				state.tick = played.scene.session.state.tick
				played.scene.session.state = state
				played.scene._older = state.duplicate(true)
				for i: int in 3:
					played.tick()
			played.begin(played.scene.session.state, seat, blow[1], blow[2])
			var looks: Array = [int(move.start) - 4, int(move.start) - 1, int(move.start)]
			for i: int in Kit.TICKS:
				var input: Array = played.words(blow[2], i, seat)
				if played.scene.session.state.fighters[seat].attack == blow[1]:
					input[1 - seat] = away
				played.tick(input)
				var fighter: Dictionary = played.scene.session.state.fighters[seat]
				if fighter.attack != blow[1] or int(fighter.attack_tick) < int(looks[0]):
					continue
				var before: int = int(move.start) - int(looks.pop_front())
				var off: float = await _apart(played, seat)
				t.ok(off <= 0.001, "%s, blow %d, %d ticks before: a fresh view's hips are %.0f mm off"
						% [blow[1], turn + 1, before, off * 1000.0])
				if looks.is_empty():
					break
			t.ok(looks.is_empty(), "%s, blow %d: looked at to the hit" % [blow[1], turn + 1])
		await played.close()


static func _apart(played: Kit, seat: int) -> float:
	var other := Kit.new()
	await other.open(NAMES)
	other.scene.session.state = played.scene.session.state.duplicate(true)
	other.scene._older = played.scene._older.duplicate(true)
	other.scene.view.draw_between(other.scene._older, other.scene.session.state, 1.0)
	for i: int in 2:
		other.scene.view.model(i).call("settle", 1.0 / 60.0)
	var off: float = played.bone(played.scene.view.model(seat), "Hips").distance_to(
			other.bone(other.scene.view.model(seat), "Hips"))
	await other.close()
	return off


static func _told(rules: Dictionary, seat: int, name: String) -> Dictionary:
	var state: Dictionary = Match.new_state(rules)
	var fighter: Dictionary = state.fighters[seat]
	Attacks.begin(fighter, state.fighters[1 - seat], name, true)
	return ReachIn.told(ViewMoves.for_body(Attacks.move_of(fighter, rules)), fighter, rules)
