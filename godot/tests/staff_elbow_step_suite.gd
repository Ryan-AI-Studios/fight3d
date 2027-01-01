# No elbow jumps while its hand hardly moves: on every draw of every strike made
# with the staff, landed and missed, an elbow goes no more than JOLT farther than
# its hand where the hand goes under STILL. The places that still do are named in
# staff_elbow_step_named.gd, each at its own figure. Needs the art.
extends RefCounted

const Tool := preload("res://tests/make_arm_turns.gd")
const Named := preload("res://tests/staff_elbow_step_named.gd")
const ArmDraws := preload("res://tests/arm_draws.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")

## In centimeters a tick.
const JOLT: float = 9.0
const STILL: float = 15.0
## Room either side of a figure, so that one on a line does not come and go.
const OVER: float = 0.5
## How far off the other stands, to be met and to be missed.
const FARS: Dictionary = {"lands": 16000, "misses": 60000}


func run(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art here, so no elbow to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var seen: PackedStringArray = []
	for name: String in Tool._strikes(strike.k.rules.fighters[0].moves):
		for how: String in FARS:
			var found: Dictionary = jolts(view, ArmDraws.of(strike, name, FARS[how]), name)
			for arm: String in found:
				var key: String = "%s|%s|%s" % [name, how, arm]
				var most: Dictionary = Named.JOLTS.get(key, {})
				for tick: int in found[arm]:
					var by: float = found[arm][tick].x
					var hand: float = found[arm][tick].y
					var held: float = most[tick] + OVER if most.has(tick) else JOLT
					t.ok(by < held or not most.has(tick) and hand >= STILL,
							"%s elbow: %.1f cm farther than its hand at tick %d" % [key, by, tick])
					seen.append("%s|%d" % [key, tick])
	for key: String in Named.JOLTS:
		for tick: int in Named.JOLTS[key]:
			t.ok(seen.has("%s|%d" % [key, tick]), "%s no longer jumps at tick %d, so take it off" % [key, tick])
	view.queue_free()
	MatchView.models = models


# Per arm, the ticks its elbow jumps at or nearly, each with how much farther
# than its hand it goes and how far the hand goes, in centimeters.
static func jolts(view: Node, draws: Array, name: String) -> Dictionary:
	var model: Node3D = view.model(0)
	model.reset()
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	model.settle(1.0 / 60.0)
	var found: Dictionary = {"Left": {}, "Right": {}}
	# The first draw is compared with the pose drawn before it.
	var was: Dictionary = {}
	for arm: String in found:
		var rest: RefCounted = model.retarget.rig
		was[arm] = [rest.at(arm + "LowerArm"), rest.at(arm + "Hand")]
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		model.settle(1.0 / 60.0)
		var rig: RefCounted = model.retarget.rig
		for arm: String in found:
			var now: Array = [rig.at(arm + "LowerArm"), rig.at(arm + "Hand")]
			if draw[4] == name:
				var elbow: float = 100.0 * (now[0] as Vector3).distance_to(was[arm][0])
				var hand: float = 100.0 * (now[1] as Vector3).distance_to(was[arm][1])
				var tick: int = int(draw[2])
				if elbow - hand >= JOLT - OVER and hand < STILL + OVER \
						and elbow - hand > (found[arm].get(tick, Vector2.ZERO) as Vector2).x:
					found[arm][tick] = Vector2(elbow - hand, hand)
			was[arm] = now
	return found
