# The sword fighter's elbows and planned turns, asked by the model suite on its
# made-up rig.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const StandIn := preload("res://view/stand_in.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Rig := preload("res://view/model/rig.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
const Turns := preload("res://view/model/turns.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Units := preload("res://view/units.gd")


# Every tick of every strike with the elbows minded, on a made-up trunk.
static func arms(t: Check, strike: Strike, stand: StandIn, model: Retarget, rig: Rig) -> void:
	model.mind_elbows()
	# Height, middle, half depth and half width of each slice of the trunk.
	for step: int in 9:
		model.arms.elbows.slices.append([0.96 + step * SwordElbow.SLICE, 0.0, 0.1, 0.13])
	model.arms.elbows.skull = Vector3(0.0, 0.09, 0.0)
	model.arms.elbows.radius = 0.11
	var skulled: float = 0.0
	var past: float = 0.0
	var sunk: float = 0.0
	var through := PackedStringArray()
	var time: float = 1000.0
	for name: String in strike.moves:
		strike.begin(name, 16000)
		model.reset()
		# A cut or thrust stays out of the trunk. This body is wider at the hips than a
		# fighter's, and the long thrust is wound up beside them.
		var most: float = 0.1 if name == "Long Thrust" else 0.04
		if strike.moves[name].kind == "kick":
			most = 0.2
		var one: float = 0.0
		for tick: int in int(strike.moves[name].total):
			strike.k.hold(0, 0)
			var fighter: Dictionary = strike.k.fighter(0)
			stand.pose(fighter, strike.k.rules, float(fighter.action_tick), float(fighter.attack_tick))
			time += 1.0
			model.wrist.plan.attack = name
			model.state("attack", float(fighter.action_tick), strike.moves[name], time, float(fighter.attack_tick))
			model.apply(stand.joints(), -100.0)
			var chest: Basis = rig.turned("UpperChest")
			var trunk: Array = model.arms.elbows.posed(rig)
			for i: int in 2:
				var side: String = "Left" if i == 0 else "Right"
				var shoulder: Vector3 = rig.at(side + "UpperArm")
				var hand: Vector3 = rig.at(side + "Hand")
				var angle: float = SwordElbow.angle(shoulder, rig.at(side + "LowerArm"), hand, chest,
						-1.0 if i == 0 else 1.0)
				if not is_nan(angle):
					var may: Vector3 = SwordElbow.limits(shoulder, hand, chest, -1.0 if i == 0 else 1.0)
					past = maxf(past, maxf(angle - may.z, may.x - angle))
				one = maxf(one, model.arms.elbows.inside(trunk, rig.at(side + "LowerArm"), hand))
				skulled = maxf(skulled, model.arms.elbows.headed(shoulder, rig.at(side + "LowerArm"), hand, 0.5))
		sunk = maxf(sunk, one)
		if one > most:
			through.append("%s %.0f cm" % [name, one * 100.0])
	t.ok(past < 25.0, "no elbow goes where a person's cannot (%.0f degrees past)" % past)
	t.ok(through.is_empty(), "no forearm goes into the trunk (worst %.0f cm; %s)"
			% [sunk * 100.0, ", ".join(through)])
	t.ok(skulled <= 0.05, "no elbow goes into the head (worst %.0f cm)" % (skulled * 100.0))
	# Standing is most of the screen time: a frame there asks little about the body.
	strike.k.reset()
	model.reset()
	var asked: int = 0
	for frame: int in 4:
		stand.pose(strike.k.fighter(0), strike.k.rules, 0.0, 0.0)
		model.state("guard", float(frame), {}, 5000.0 + frame)
		asked = model.arms.elbows.asked_of
		model.apply(stand.joints(), -100.0)
		asked = model.arms.elbows.asked_of - asked
	t.ok(asked <= 30, "a standing frame asks little about the body (%d times)" % asked)


# A turn worked out from a pose that has since changed would be a wrong one.
static func turns(t: Check, strike: Strike) -> void:
	var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
	var stale: Array[String] = []
	for name: String in Turns.TURNS:
		if not strike.moves.has(name) or TurnPlan.key(strike.moves[name], height) != Turns.TURNS[name][0]:
			stale.append(name)
		# Six numbers a tick, for every tick up to the last live one and on into the recovery.
		var rows: Array = Turns.TURNS[name][1]
		if rows.size() % TurnPlan.WIDE != 0 or rows.size() / TurnPlan.WIDE \
				< int(strike.moves[name].start) + int(strike.moves[name].live) - 1:
			stale.append(name + " (rows)")
	t.ok(not Turns.TURNS.is_empty() and stale.is_empty(), "the sword's turns fit the moves; after a change to"
			+ " a cut run godot --headless --path godot --script res://tests/make_turns.gd (stale: %s)"
			% ", ".join(stale))
