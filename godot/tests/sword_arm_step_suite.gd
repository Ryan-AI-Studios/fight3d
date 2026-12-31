# The sword fighter's planned second arm, on the finished model: how far an elbow
# moves in a tenth of a tick, and how deep the second arm is in his chest or
# head, landed and missed. Each strike is held to what it measured. The plans must
# fit the moves as they are now. The elbows need the art.
extends RefCounted

const ArmDraws := preload("res://tests/arm_draws.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const SwordArms := preload("res://view/model/sword_arms.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Units := preload("res://view/units.gd")

## Per planned strike: the most an elbow may move in a tenth of a tick, and the
## most the second arm may be in the body, both in centimeters. What is over the
## usual is the fault left, held to its measured figure.
const CEILINGS: Dictionary = {
	"Heaven Splitter": [12.0, 2.0],
	"Root Splitter": [24.0, 10.0],
	"Straight Cut": [10.0, 5.0],
}


func run(t: RefCounted) -> void:
	for name: String in SwordArms.ARMS:
		t.ok(CEILINGS.has(name), "%s is planned and has no ceiling" % name)
	var kit := Strike.new(["itsuki", "shihou"])
	var height: float = float(kit.k.rules.fighters[0].height) / Units.METER
	for name: String in SwordArms.ARMS:
		var entry: Array = SwordArms.ARMS[name]
		# Against the move as the plan was made: a changed time only stretches it.
		var made: Array = entry[0]
		var move: Dictionary = kit.moves[name].merged(
				{"start": made[0], "live": made[1], "total": made[2]}, true)
		t.ok(TurnPlan.key(move, height) == entry[2], ("%s: its arm plan fits the move; after a change to it"
				+ " run godot --headless --path godot --script res://tests/make_sword_arms.gd") % name)
	if Art.manifest("itsuki").is_empty():
		t.ok(true, "no art here, so no elbow to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["itsuki", "shihou"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node3D = view.model(0)
	for name: String in CEILINGS:
		var most: Array = [0.0, 0.0]
		for far: int in [16000, 80000]:
			model.reset()
			var draws: Array = ArmDraws.of(strike, name, far)
			view.draw_between(draws[0][0], draws[0][0], 1.0)
			var last: Array = []
			for draw: Array in draws:
				if not draw[3]:
					view.draw_between(draw[0], draw[1], 1.0)
					continue
				for part: int in range(1, 11):
					view.draw_between(draw[0], draw[1], part / 10.0)
					var now: Array = [model.retarget.rig.at("LeftLowerArm"),
							model.retarget.rig.at("RightLowerArm")]
					for i: int in last.size():
						most[0] = maxf(most[0], 100.0 * (now[i] as Vector3).distance_to(last[i]))
					last = now
				most[1] = maxf(most[1], 100.0 * model.retarget.arms.sunk_arm())
		var held: Array = CEILINGS[name]
		t.ok(most[0] <= held[0], "%s: an elbow moves %.1f cm in a tenth of a tick, %.1f at most"
				% [name, most[0], held[0]])
		t.ok(most[1] <= held[1], "%s: the second arm is %.1f cm in the body, %.1f at most"
				% [name, most[1], held[1]])
	view.queue_free()
	MatchView.models = models
