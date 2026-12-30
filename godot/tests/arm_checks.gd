# Itsuki's arms through the turns planned for some of his cuts, on the drawn
# skeleton: hands on the hilt, elbows in range and nothing turning suddenly.
extends RefCounted

const Check := preload("res://tests/check.gd")
const StandIn := preload("res://view/stand_in.gd")
const Rig := preload("res://view/model/rig.gd")
const Retarget := preload("res://view/model/retarget.gd")
const Wrist := preload("res://view/model/wrist.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const SwordElbowChecks := preload("res://tests/sword_elbow_checks.gd")


## skeleton must be in the tree. Leaves strike.moves as it was.
static func run(t: Check, strike: RefCounted, names: Array, skeleton: Skeleton3D, said: String) -> void:
	var height: float = 1.75
	var rig := Rig.new(skeleton, 1.0)
	var model := Retarget.new(rig, height, Basis(Vector3.RIGHT, -PI * 0.5), {})
	# The plan is for these arms, whatever the test skeleton's measure.
	model.wrist.plan.arms = Vector2(TurnPlan.Turns.ARMS[0], TurnPlan.Turns.ARMS[1])
	var stand := StandIn.new()
	stand.build(height, Color.WHITE)
	var all: Dictionary = strike.moves
	var chosen: Dictionary = {}
	var jumps: int = 0
	var hovering: int = 0
	var time: float = 0.0
	for name: String in names:
		chosen[name] = all[name]
		strike.begin(name, 16000)
		model.reset()
		for tick: int in int(all[name].total):
			strike.k.hold(0, 0)
			var fighter: Dictionary = strike.k.fighter(0)
			stand.pose(fighter, strike.k.rules, float(fighter.action_tick), float(fighter.attack_tick))
			time += 1.0
			model.wrist.plan.attack = name
			model.state("attack", float(fighter.action_tick), all[name], time, float(fighter.attack_tick))
			var was := Vector2(model.wrist.roll, model.wrist.swing)
			var leant: Vector3 = model.wrist.lean
			model.apply(stand.joints(), -100.0)
			if tick > 0 and (absf(wrapf(model.wrist.roll - was.x, -180.0, 180.0)) > Wrist.PER_TICK + 0.1
					or absf(model.wrist.swing - was.y) > Wrist.PER_TICK + 0.1
					or leant.distance_to(model.wrist.lean) > deg_to_rad(Wrist.LEAN_TICK) + 0.001):
				jumps += 1
			hovering += 1 if not model.off_hand.free and model.off_hand.gap > 0.02 else 0
	t.ok(jumps == 0, "%s: the hand, elbow and blade never turn suddenly (%d)" % [said, jumps])
	t.ok(hovering == 0, "%s: the other hand is on the hilt or clearly free (%d)" % [said, hovering])
	strike.moves = chosen
	SwordElbowChecks.arms(t, strike, stand, model, rig)
	strike.moves = all
	stand.free()
