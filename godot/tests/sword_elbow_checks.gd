# The sword fighter's elbows and planned turns, asked by the model suite on its
# made-up rig.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const StandIn := preload("res://view/stand_in.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Rig := preload("res://view/model/rig.gd")
const SwordElbow := preload("res://view/model/sword_elbow.gd")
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
	var bent_arms: int = 0
	var sunk: float = 0.0
	var through := PackedStringArray()
	var let_go := PackedStringArray()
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
			var move: Dictionary = strike.moves[name]
			var on: int = int(fighter.attack_tick)
			# A two-handed cut holds on with both wherever it can hit.
			if move.kind != "kick" and not model.lunge.one_handed and on >= int(move.start) \
					and on < int(move.start) + int(move.live) and model.off_hand.free:
				let_go.append("%s %d" % [name, on])
			var chest: Basis = rig.turned("UpperChest")
			var trunk: Array = model.arms.elbows.posed(rig)
			for i: int in 2:
				var side: String = "Left" if i == 0 else "Right"
				var shoulder: Vector3 = rig.at(side + "UpperArm")
				var hand: Vector3 = rig.at(side + "Hand")
				var angle: float = SwordElbow.angle(shoulder, rig.at(side + "LowerArm"), hand, chest,
						-1.0 if i == 0 else 1.0)
				if not is_nan(angle):
					bent_arms += 1
					var may: Vector3 = SwordElbow.limits(shoulder, hand, chest, -1.0 if i == 0 else 1.0)
					past = maxf(past, maxf(angle - may.z, may.x - angle))
				one = maxf(one, model.arms.elbows.inside(trunk, rig.at(side + "LowerArm"), hand))
				skulled = maxf(skulled, model.arms.elbows.headed(shoulder, rig.at(side + "LowerArm"), hand, 0.5))
		sunk = maxf(sunk, one)
		if one > most:
			through.append("%s %.0f cm" % [name, one * 100.0])
	t.ok(past < 25.0 and bent_arms > 0,
			"no elbow goes where a person's cannot (%.0f degrees past, %d looked at)" % [past, bent_arms])
	t.ok(let_go.is_empty(), "no two-handed cut lets go while it can hit (%s)" % ", ".join(let_go))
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
	_caches(t, model, rig)


# What is kept from before is dropped where it no longer holds, and no width of
# trunk is skipped.
static func _caches(t: Check, model: Retarget, rig: Rig) -> void:
	var elbows: SwordElbow = model.arms.elbows
	elbows.slices = [[1.0, 0.1, 0.1, 0.3]]
	elbows.measure(rig)
	elbows.slices = [[1.0, 0.1, 0.1, 0.3]]
	var trunk: Array = elbows.posed(rig)
	var wide: Vector3 = (trunk[0][0] as Transform3D).affine_inverse() * Vector3(0.1, 1.0, 0.3)
	for bone: Array in trunk:
		if not (bone[1] as Array).is_empty():
			wide = (bone[0] as Transform3D).affine_inverse() * Vector3(0.1, 1.0, 0.3)
	t.ok(elbows.depth(trunk, wide) > 0.0, "a broad trunk is minded out to its own side")
	elbows.cleared(trunk, Vector3(0.0, 1.4, 0.2), Vector3(0.3, 1.0, 0.1), Basis.IDENTITY, 1.0, 0.0, 0.25, 0.24)
	elbows.measure(rig)
	t.ok(elbows._said == [[], []] and elbows._posed_for.is_empty(),
			"a body measured again keeps no answer for the last one")
	# A hand just short of the hilt still reaches it, and the shoulder is put back.
	var arm: RefCounted = model.arms
	var chest: Basis = rig.turned("UpperChest")
	var palm: Vector3 = arm.place(0, Vector3(0.3, 1.2, -0.1), Basis.IDENTITY, chest)
	var socket: Vector3 = rig.at("LeftUpperArm")
	var short: Vector3 = palm + Vector3(0.025, 0.0, 0.0)
	arm.since = 6.0
	arm.call("_close_gap", short)
	t.ok(rig.at("WeaponL").distance_to(short) < 0.001 and arm.gap < 0.001, "the second hand reaches the hilt")
	arm.place(0, palm, Basis.IDENTITY, chest)
	t.ok(rig.at("LeftUpperArm").distance_to(socket) < 0.001, "its shoulder is back in place after")
	model.wrist._looking = true
	model.wrist._looked = true
	model.wrist.reset()
	t.ok(not model.wrist._looking and not model.wrist._looked, "a reset wrist may look everywhere again")


# A turn worked out from a pose that has since changed would be a wrong one.
static func turns(t: Check, strike: Strike) -> void:
	var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
	var stale: Array[String] = []
	for name: String in TurnPlan.TURNS:
		if not strike.moves.has(name):
			stale.append(name + " (no such move)")
			continue
		if TurnPlan.key(strike.moves[name], height) != TurnPlan.TURNS[name][0]:
			stale.append(name)
		# Six numbers a tick, for every tick up to the last live one and on into the recovery.
		var rows: Array = TurnPlan.TURNS[name][1]
		if rows.size() % TurnPlan.WIDE != 0 or rows.size() / TurnPlan.WIDE \
				< int(strike.moves[name].start) + int(strike.moves[name].live) - 1:
			stale.append(name + " (rows)")
	t.ok(not TurnPlan.TURNS.is_empty() and stale.is_empty(), "the sword's turns fit the moves; after a change to"
			+ " a cut run godot --headless --path godot --script res://tests/make_turns.gd (stale: %s)"
			% ", ".join(stale))
