# Shihou's elbows stay where a living one could be: the rule itself, on every
# tick of every move and action of the stand-in, and on the finished model when
# the private art is here.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")
const ArmDraws := preload("res://tests/arm_draws.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Art := preload("res://view/model/art.gd")
const ElbowRange := preload("res://view/model/elbow_range.gd")
const MonkeyStaff := preload("res://view/monkey/monkey_staff.gd")
## Away from a blow an elbow may be this much further out, to spare a wrist.
const GIVE: float = 0.073

## Elbows the finished model has out of the range, each held to its measured
## figure in centimeters. They are not accepted. One that is back in the range
## fails too, so the list cannot go stale.
const NAMED: Dictionary = {"Pole Drop Right": 3.7, "long Pole Drop Right": 3.6, "Felled Tree Right": 5.5}

## Half of the stand-in's arm, one bone.
const BONE: float = 0.33
## An elbow this far outside the range, in meters, is at fault.
const FAULT: float = 0.03
const ACTIONS: Array[String] = ["idle", "walk", "run", "dash", "guard", "duck", "blockstun",
		"takeoff", "air", "land", "throw", "holding", "held", "toss", "broke", "deflect", "stagger",
		"launched", "fall", "lie", "roll", "rise", "dazed", "perch", "hop_off", "false_step",
		"stone_echo"]
var _rules: Dictionary


func run(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	_rules = Loader.load_rules(names).rules
	_brought_in(t)
	_no_switch(t)
	_stand_in(t)
	_model(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


# The elbow the rule gives for one asked to go a way, the hand before the
# shoulder by so much and above it by so much.
static func _elbow(hand: Vector3, asked: Vector3, side: float) -> Vector3:
	var line: Vector3 = hand.normalized()
	var way: Vector3 = ElbowRange.pole(Vector3.ZERO, hand, Basis.IDENTITY, side, asked, BONE, BONE)
	way = (way - line * way.dot(line)).normalized()
	var along: float = hand.length() * 0.5
	return line * along + way * sqrt(maxf(BONE * BONE - along * along, 0.0))


func _brought_in(t: Check) -> void:
	var hand := Vector3(0.3, -0.3, 0.1)
	for case: Array in [["before the line", Vector3(1.0, 0.0, 0.2)],
			["above the shoulder", Vector3(0.0, 1.0, 0.3)], ["into the body", Vector3(-0.2, 0.0, -1.0)]]:
		var bare: Vector3 = (case[1] as Vector3)
		var line: Vector3 = hand.normalized()
		var square: Vector3 = (bare - line * bare.dot(line)).normalized()
		var raw: Vector3 = hand * 0.5 + square * sqrt(BONE * BONE - hand.length_squared() * 0.25)
		var was: Vector3 = ElbowRange.outside(Vector3.ZERO, raw, hand, Basis.IDENTITY, 1.0)
		var now: Vector3 = ElbowRange.outside(Vector3.ZERO, _elbow(hand, bare, 1.0), hand,
				Basis.IDENTITY, 1.0)
		t.ok(maxf(was.x, maxf(was.y, was.z)) > FAULT and maxf(now.x, maxf(now.y, now.z)) < 0.001,
				"an elbow asked %s is brought into the range: %s, then %s" % [case[0], was, now])
	# With the hand overhead it goes where it is asked.
	var high := Vector3(0.1, 0.5, 0.1)
	var asked := Vector3(1.0, 0.0, 0.0)
	t.ok(ElbowRange.pole(Vector3.ZERO, high, Basis.IDENTITY, 1.0, asked, BONE, BONE) == asked,
			"above the shoulder nothing is asked of it")


# As the hand rises past the shoulder the elbow is let go of a little at a time.
func _no_switch(t: Check) -> void:
	var most: float = 0.0
	var before := Vector3.INF
	for step: int in 81:
		var at: Vector3 = _elbow(Vector3(0.35, -0.3 + step * 0.005, 0.1), Vector3(0.6, 0.7, 0.3), 1.0)
		if before != Vector3.INF:
			most = maxf(most, at.distance_to(before))
		before = at
	t.ok(most < 0.03, "no switch as the hand rises: %.3f m in 5 mm of it" % most)


# Every case as [name, long, ticks].
func _cases() -> Array:
	var out: Array = []
	var moves: Dictionary = _rules.fighters[0].moves
	for name: String in moves:
		out.append([name, 0, int(moves[name].total)])
		if moves[name].has("long"):
			out.append([name, 1, int(moves[name].long.total)])
	for name: String in ACTIONS:
		out.append([name, 0, 40])
	return out


func _state(base: Dictionary, case: Array, tick: int) -> Dictionary:
	var name: String = case[0]
	var move: Dictionary = _rules.fighters[0].moves.get(name, {})
	if case[1] == 1:
		move = move.long
	var state: Dictionary = base.duplicate(true)
	state.tick += tick
	for i: int in 2:
		state.fighters[i].x = 0 if i == 0 else (27000 if move.is_empty() else int(move.reach) + 2000)
		state.fighters[i].z = 0
		state.fighters[i].facing = 0 if i == 0 else int(Units.TURN) >> 1
	var fighter: Dictionary = state.fighters[0]
	fighter.action_tick = tick
	if not move.is_empty():
		fighter.merge({"action": "attack", "attack": name, "attack_tick": tick, "long": case[1]}, true)
		if move.direction == "air":
			fighter.y = 6000
		elif move.direction == "perch":
			fighter.perch = 40 + tick
		return state
	fighter.action = name
	if name == "perch":
		fighter.perch = tick
	elif name == "hop_off":
		fighter.off_perch = 40
	return state


static func _far(shoulder: Vector3, elbow: Vector3, hand: Vector3, chest: Basis,
		side: float) -> float:
	var over: Vector3 = ElbowRange.outside(shoulder, elbow, hand, chest, side)
	return maxf(over.x, maxf(over.y, over.z))


# The least an elbow of this arm can be outside the range: a hand drawn in
# close leaves it nowhere good to be.
static func _best(shoulder: Vector3, hand: Vector3, chest: Basis, side: float, upper: float,
		lower: float) -> float:
	var line: Vector3 = (hand - shoulder).normalized()
	var span: float = clampf(shoulder.distance_to(hand), absf(upper - lower) + 0.001,
			upper + lower - 0.001)
	var along: float = (upper * upper + span * span - lower * lower) / (2.0 * span)
	var off: float = sqrt(maxf(upper * upper - along * along, 0.0))
	var across: Vector3 = line.cross(Vector3.UP if absf(line.y) < 0.9 else Vector3.RIGHT).normalized()
	var best: float = INF
	for turn: int in 72:
		var elbow: Vector3 = shoulder + line * along + across.rotated(line, TAU * turn / 72.0) * off
		best = minf(best, _far(shoulder, elbow, hand, chest, side))
	return best


# The rule on the stand-in's own shoulders, hands and elbows: wherever an elbow
# can be brought into the range, it is.
func _stand_in(t: Check) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var base: Dictionary = Match.new_state(_rules)
	var worst: float = 0.0
	var where: String = ""
	var checked: int = 0
	for case: Array in _cases():
		for tick: int in range(1, int(case[2]) + 1):
			var fighter: Dictionary = _state(base, case, tick).fighters[0]
			body.call("pose", fighter, _rules, float(tick), float(tick) - 1.0, {})
			var joints: Dictionary = body.call("joints")
			var chest: Basis = (joints.trunk as Transform3D).basis.orthonormalized()
			for i: int in 2:
				var side: float = -1.0 if i == 0 else 1.0
				var shoulder: Vector3 = joints.shoulders[i]
				var hand: Vector3 = joints.off_hand if i == 0 else (joints.sword as Transform3D).origin
				var asked: Vector3 = (joints.elbows[i] as Vector3) - (shoulder + hand) * 0.5
				var bone: float = maxf(BONE, shoulder.distance_to(hand) * 0.5 + 0.001)
				var way: Vector3 = ElbowRange.pole(shoulder, hand, chest, side, asked, bone, bone)
				var line: Vector3 = (hand - shoulder).normalized()
				way = (way - line * way.dot(line)).normalized()
				var half: float = shoulder.distance_to(hand) * 0.5
				var elbow: Vector3 = shoulder + line * half + way * sqrt(maxf(bone * bone - half * half, 0.0))
				if ElbowRange.weight(shoulder, hand, chest) < 0.999:
					continue
				checked += 1
				var far: float = _far(shoulder, elbow, hand, chest, side) \
						- _best(shoulder, hand, chest, side, bone, bone)
				if far > worst:
					worst = far
					where = "%s tick %d %s" % [case[0], tick, "left" if i == 0 else "right"]
	t.ok(checked > 0, "the rule was asked about some stand-in elbow")
	t.ok(worst <= FAULT, "the rule puts every stand-in elbow as well as it can be: %.3f m worse (%s)" % [worst, where])
	body.free()


func _bone(skeleton: Skeleton3D, name: String) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name))


# A case's draws: [the state before, the state, its tick, whether to measure]. A
# strike that only comes out of another one that met is played out of it, as in a
# match; the rest are made by hand, straight from the guard.
func _draws(base: Dictionary, case: Array) -> Array:
	if _timed(case[0]):
		return ArmDraws.of(Strike.new(["shihou", "itsuki"]), case[0])
	var out: Array = []
	var older: Dictionary = _state(base, case, 1)
	for tick: int in range(1, int(case[2]) + 1):
		var state: Dictionary = _state(base, case, tick)
		out.append([older, state, tick, true])
		older = state
	return out


# Whether the move only comes out of another one that met.
func _timed(name: String) -> bool:
	var moves: Dictionary = _rules.fighters[0].moves
	return moves.keys().any(func(other: String) -> bool: return String(moves[other].get("rhythm", "")) == name)


func _model(t: Check) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no finished model, so its elbows are not checked")
		return
	# The runner turns the models off, and it is the finished one that is measured.
	var models: bool = MatchView.models
	MatchView.models = true
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(_rules)
	var model: Node3D = view.model(0)
	t.ok(model != null, "he has his model")
	if model == null:
		view.free()
		MatchView.models = models
		return
	model.set_process(false)
	var skeleton: Skeleton3D = model.skeleton
	var rest: Basis = (skeleton.global_transform
			* skeleton.get_bone_global_rest(skeleton.find_bone("UpperChest"))).basis
	var base: Dictionary = Match.new_state(_rules)
	var faults: Dictionary = {}
	var checked: int = 0
	for case: Array in _cases():
		model.reset()
		var move: Dictionary = _rules.fighters[0].moves.get(case[0], {})
		if case[1] == 1:
			move = move.long
		var fresh: int = 0
		for draw: Array in _draws(base, case):
			view.observe(draw[1])
			view.draw_between(draw[0], draw[1], 1.0)
			model.settle(1.0 / 60.0)
			if not draw[3]:
				continue
			fresh += 1
			var tick: int = draw[2]
			var chest: Basis = (_bone(skeleton, "UpperChest").basis * rest.inverse()).orthonormalized() \
					* Basis(Vector3.UP, model.rotation.y)
			for side: String in ["Left", "Right"]:
				var shoulder: Vector3 = _bone(skeleton, side + "UpperArm").origin
				var elbow: Vector3 = _bone(skeleton, side + "LowerArm").origin
				var hand: Vector3 = _bone(skeleton, side + "Hand").origin
				var sign_of: float = -1.0 if side == "Left" else 1.0
				# Where the range is only partly asked, the elbow is only partly moved.
				if ElbowRange.weight(shoulder, hand, chest) < 0.999:
					continue
				checked += 1
				var far: float = _far(shoulder, elbow, hand, chest, sign_of) - _best(shoulder, hand,
						chest, sign_of, shoulder.distance_to(elbow), elbow.distance_to(hand))
				var name: String = "%s%s %s" % ["long " if case[1] == 1 else "", case[0], side]
				if not move.is_empty():
					far -= GIVE * MonkeyStaff.phase(move, float(tick) - 1.0).y
				if far > FAULT and far > float(faults.get(name, [0.0])[0]):
					faults[name] = [far, tick]
		# A timed blow that never came out would pass unlooked at. None has a long
		# form today; one that gets it has to be played out long here.
		if _timed(case[0]):
			t.ok(case[1] == 0 and fresh > 0, "the timed %s was played out and looked at" % case[0])
	var listed: PackedStringArray = []
	for name: String in faults:
		if float(faults[name][0]) * 100.0 <= float(NAMED.get(name, 0.0)):
			continue
		listed.append("%s %.0f cm at %d" % [name, float(faults[name][0]) * 100.0, faults[name][1]])
	t.ok(checked > 0, "the model's elbows were looked at")
	t.ok(listed.is_empty(), "the model's elbows are in the range wherever its arm can be: %s" % ", ".join(listed))
	var gone: Array = NAMED.keys().filter(func(name: String) -> bool: return not faults.has(name))
	t.ok(gone.is_empty(), "named elbows are back in the range, so take them off: %s" % ", ".join(gone))
	view.free()
	MatchView.models = models
