# The sword fighter's free elbow as he draws his running thrust back. His hands
# are high beside the rear shoulder, and the arm that crosses to them cannot hang
# without going into his chest. Needs the art.
extends RefCounted

const ElbowRange := preload("res://tests/elbow_range_suite.gd")
const ArmDraws := preload("res://tests/arm_draws.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")

## The most the left elbow may stand out of the range, in centimeters: what is
## left of the fault, held to its measured figure. A hand further forward
## would give 6 cm, and take the thrust's draw back away.
const MOST: float = 9.5
## Below this it is not out at all, and the figure above is to be taken off.
const FAULT: float = 3.0


func run(t: RefCounted) -> void:
	if Art.manifest("itsuki").is_empty():
		t.skip("art", "no art here, so no elbow to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["itsuki", "shihou"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node3D = view.model(0)
	model.reset()
	var draws: Array = ArmDraws.of(strike, "Storm Lunge")
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	var worst: float = 0.0
	var at: int = 0
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		if not draw[3]:
			continue
		var out: float = _out(model)
		if out > worst:
			worst = out
			at = int(draw[2])
	t.ok(worst <= MOST, "Storm Lunge's left elbow is %.1f cm out at tick %d, %.1f at most"
			% [worst, at, MOST])
	t.ok(worst > FAULT, "Storm Lunge's left elbow is back in the range (%.1f cm): take its figure off"
			% worst)
	view.queue_free()
	MatchView.models = models


static func _out(model: Node3D) -> float:
	var rig: RefCounted = model.retarget.rig
	var chest: Basis = rig.turned("UpperChest")
	var shoulder: Vector3 = rig.at("LeftUpperArm")
	var elbow: Vector3 = rig.at("LeftLowerArm")
	var hand: Vector3 = rig.at("LeftHand")
	return 100.0 * (ElbowRange._far(shoulder, elbow, hand, chest, -1.0) - ElbowRange._best(shoulder,
			hand, chest, -1.0, shoulder.distance_to(elbow), elbow.distance_to(hand)))
