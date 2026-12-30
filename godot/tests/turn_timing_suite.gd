# The sword's planned turns when a cut's start is changed: each phase of the plan
# stretches with its move, the hit lands on the same pose, and the arms stay
# inside the limits the model suite holds them to.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const StandIn := preload("res://view/stand_in.gd")
const Units := preload("res://view/units.gd")
const Rig := preload("res://view/model/rig.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Wrist := preload("res://view/model/wrist.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const ModelSuite := preload("res://tests/model_suite.gd")
const SwordElbowChecks := preload("res://tests/sword_elbow_checks.gd")


func run(t: Check) -> void:
	_marks(t)
	_said(t)
	_anchors(t)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	for change: int in [-2, 2]:
		var made: Skeleton3D = ModelSuite._skeleton()
		tree.root.add_child(made)
		_arms(t, change, made)
		made.free()


# A move's timing as the loader has it, from start, live and rest.
func _move(start: int, live: int, rest: int) -> Dictionary:
	return {"start": start, "live": live, "total": start + live - 1 + rest}


func _marks(t: Check) -> void:
	var made: Array = [20, 3, 44]
	var same: Dictionary = _move(20, 3, 22)
	for time: float in [-1.0, 0.0, 7.3, 19.4, 21.99, 44.0, 60.0]:
		t.ok(TurnPlan.retimed(time, same, made) == time, "an unchanged timing changes nothing at %s" % time)
	for start: int in [18, 22]:
		var move: Dictionary = _move(start, 3, 22)
		# The first live tick as it is drawn, the last one and the end.
		for pair: Array in [[0.0, 0.0], [start - 1.0, 19.0], [start, 20.0], [start + 2.0, 22.0],
				[float(move.total), 44.0]]:
			t.ok(TurnPlan.retimed(pair[0], move, made) == pair[1], "start %d: tick %s reads tick %s, not %s"
					% [start, pair[0], pair[1], TurnPlan.retimed(pair[0], move, made)])
		var last: float = -1.0
		for i: int in 500:
			var read: float = TurnPlan.retimed(i * 0.1, move, made)
			t.ok(read > last, "start %d: the plan never runs back (%.1f)" % [start, i * 0.1])
			last = read
	var slow: Dictionary = _move(20, 1, 30)
	t.ok(TurnPlan.retimed(20.0, slow, made) == 20.0, "a single live tick is read as the first")


# Every entry says the timing it was made at, and that is its move's.
func _said(t: Check) -> void:
	var moves: Dictionary = Strike.new().moves
	for name: String in TurnPlan.TURNS:
		var entry: Array = TurnPlan.TURNS[name]
		var move: Dictionary = moves[name]
		t.equal(entry[2] if entry.size() > 2 else [], [int(move.start), int(move.live), int(move.total)],
				name + " says when it was made")


# What the plan gives at the first live tick, the last and the end of a changed
# move is what it gives at those of the timing it was made at.
func _anchors(t: Check) -> void:
	var strike := Strike.new()
	var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
	var plan := TurnPlan.new()
	plan.arms = Vector2(TurnPlan.Turns.ARMS[0], TurnPlan.Turns.ARMS[1])
	var seen: int = 0
	for name: String in TurnPlan.TURNS:
		var made: Dictionary = strike.moves[name]
		plan.attack = name
		for change: int in [-2, 2]:
			var move: Dictionary = made.duplicate()
			move.start = int(made.start) + change
			move.total = int(made.total) + change
			for pair: Array in [[move.start - 1, made.start - 1],
					[move.start + move.live - 2, made.start + made.live - 2], [move.total, made.total]]:
				plan.at(float(pair[0]), move, height)
				var got: Array = plan.now()
				plan.at(float(pair[1]), made, height)
				var wanted: Array = plan.now()
				seen += 0 if wanted.is_empty() else 1
				t.equal(got, wanted, "%s, start %+d: tick %d gives what tick %d did" % [name, change,
						pair[0], pair[1]])
	t.ok(seen > 0, "the plan was seen to hold somewhere")


func _arms(t: Check, change: int, made: Skeleton3D) -> void:
	var strike := Strike.new()
	var height: float = 1.75
	var changed: Array[String] = []
	var moves: Dictionary = strike.k.rules.fighters[0].moves
	for name: String in TurnPlan.TURNS:
		var move: Dictionary = moves[name]
		move.start = int(move.start) + change
		move.total = int(move.total) + change
		changed.append(name)
	strike.moves = Strike.plain(moves)
	var rig := Rig.new(made, 1.0)
	var model := Retarget.new(rig, height, Basis(Vector3.RIGHT, -PI * 0.5), {})
	# The plan is for these arms, and must hold at the new timing.
	model.wrist.plan.arms = Vector2(TurnPlan.Turns.ARMS[0], TurnPlan.Turns.ARMS[1])
	var unheld := PackedStringArray()
	for name: String in changed:
		model.wrist.plan.attack = name
		model.wrist.plan.at(float(moves[name].start), strike.moves[name],
				float(strike.k.rules.fighters[0].height) / Units.METER)
		if model.wrist.plan.now().is_empty():
			unheld.append(name)
	t.ok(unheld.is_empty() and not changed.is_empty(), "start %+d: every plan still holds: %s"
			% [change, ", ".join(unheld)])
	var stand := StandIn.new()
	stand.build(height, Color.WHITE)
	var jumps: int = 0
	var hovering: int = 0
	var time: float = 0.0
	for name: String in changed:
		strike.begin(name, 16000)
		model.reset()
		for tick: int in int(strike.moves[name].total):
			strike.k.hold(0, 0)
			var fighter: Dictionary = strike.k.fighter(0)
			stand.pose(fighter, strike.k.rules, float(fighter.action_tick), float(fighter.attack_tick))
			time += 1.0
			model.wrist.plan.attack = name
			model.state("attack", float(fighter.action_tick), strike.moves[name], time,
					float(fighter.attack_tick))
			var was := Vector2(model.wrist.roll, model.wrist.swing)
			var leant: Vector3 = model.wrist.lean
			model.apply(stand.joints(), -100.0)
			if tick > 0 and (absf(wrapf(model.wrist.roll - was.x, -180.0, 180.0)) > Wrist.PER_TICK + 0.1
					or absf(model.wrist.swing - was.y) > Wrist.PER_TICK + 0.1
					or leant.distance_to(model.wrist.lean) > deg_to_rad(Wrist.LEAN_TICK) + 0.001):
				jumps += 1
			hovering += 1 if not model.off_hand.free and model.off_hand.gap > 0.02 else 0
	t.ok(jumps == 0, "start %+d: the hand, elbow and blade never turn suddenly (%d)" % [change, jumps])
	t.ok(hovering == 0, "start %+d: the other hand is on the hilt or clearly free (%d)" % [change, hovering])
	SwordElbowChecks.arms(t, strike, stand, model, rig)
	stand.free()
