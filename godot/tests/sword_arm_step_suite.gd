# The sword fighter's elbows through every strike, landed and missed, a tick at a
# time on the finished model: an elbow that moves while its hand all but stands is
# a twitch. Those left are named below. Also Back Heel's blade, the planned arm's
# depth in his chest or head, that Falling Leaf's raised sword does not swing his
# chest, and that the plans fit the moves. Needs the art.
extends RefCounted

const ArmDraws := preload("res://tests/arm_draws.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const SwordArms := preload("res://view/model/sword_arms.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const Units := preload("res://view/units.gd")

## A twitch: the hand moves under STILL centimeters in a tick and its elbow at
## least BEYOND more than that. The hand is the hilt's, or in a kick each its own.
const STILL: float = 12.0
const BEYOND: float = 12.0
## The most Back Heel's blade turns in a tick, in degrees.
const BLADE_TURN: float = 20.0
## Per planned strike, the most the second arm may be in the body, in centimeters.
const DEPTH: Dictionary = {"Heaven Splitter": 2.0}
## The twitches left at each distance, as "attack tick and arm": looked at on a sheet and either
## read as a swing or left to stand. One that has gone is taken off.
const KNOWN: Dictionary = {
	# The loose left elbow goes out and round, over four ticks.
	"Lee Side": {16000: ["7 L", "8 L", "9 L", "10 L"], 80000: ["7 L", "8 L", "9 L", "10 L"]},
	# 12 and 42 are the hand letting go, near only; 45 and 46 are the arm on its
	# way back to the hilt, spread from attack tick 43. Missed, it also goes round
	# the hilt to the guard's side on that way.
	"Storm Lunge": {16000: ["12 L", "42 L", "46 L"], 80000: ["45 L", "46 L"]},
	"Long Thrust": {16000: ["15 L", "15 R"]},
	"Second Wind": {16000: ["19 L"]},
	"Heel": {16000: ["22 R"]},
	"Ankle Tap": {16000: ["26 R"], 80000: ["26 R"]},
}
## The most Falling Leaf's chest turns in one of ticks 8 to 14, in degrees, by how
## far off the other stands: his sword is overhead and he has no turn to make. A
## little over what is measured; beyond 20000 the chest still drifts 10 a tick.
const LEAF_TURN: Dictionary = {16000: 3.0, 18000: 3.0, 20000: 3.0, 22000: 12.0, 60000: 12.0}
const BONES: Array[String] = ["LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]


func run(t: RefCounted) -> void:
	var strike := Strike.new(["itsuki", "shihou"])
	var height: float = float(strike.k.rules.fighters[0].height) / Units.METER
	for name: String in SwordArms.ARMS:
		t.ok(DEPTH.has(name), "%s is planned and has no depth ceiling" % name)
		var entry: Array = SwordArms.ARMS[name]
		# Against the move as the plan was made: a changed time only stretches it.
		var made: Array = entry[0]
		var move: Dictionary = strike.moves[name].merged(
				{"start": made[0], "live": made[1], "total": made[2]}, true)
		t.ok(TurnPlan.key(move, height) == entry[2], ("%s: its arm plan fits the move; after a change to it"
				+ " run godot --headless --path godot --script res://tests/make_sword_arms.gd") % name)
	if Art.manifest("itsuki").is_empty():
		t.ok(true, "no art here, so no elbow to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node3D = view.model(0)
	for name: String in strike.moves:
		var turned: float = 0.0
		var sunk: float = 0.0
		for far: int in [16000, 80000]:
			# Each distance apart, or a known twitch near would hide a new one far.
			var found: Dictionary = {}
			model.reset()
			var draws: Array = ArmDraws.of(strike, name, far)
			view.draw_between(draws[0][0], draws[0][0], 1.0)
			var last: Array = []
			var pointed := Vector3.ZERO
			for draw: Array in draws:
				view.draw_between(draw[0], draw[1], 1.0)
				var skeleton: Skeleton3D = model.retarget.rig.skeleton
				var now: Array = BONES.map(func(bone: String) -> Vector3:
					return skeleton.global_transform \
							* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
				var way: Vector3 = (model.retarget.point - model.retarget.rig.at("RightHand")).normalized()
				if draw[4] == name and not last.is_empty():
					_twitches(found, now, last, strike.moves[name].kind == "kick", int(draw[2]))
					turned = maxf(turned, rad_to_deg(way.angle_to(pointed)))
					sunk = maxf(sunk, 100.0 * model.retarget.arms.sunk_arm())
				last = now
				pointed = way
			var known: Array = KNOWN.get(name, {}).get(far, [])
			var fresh: Array = found.keys().filter(
					func(one: String) -> bool: return not known.has(one))
			var gone: Array = known.filter(func(one: String) -> bool: return not found.has(one))
			t.ok(fresh.is_empty(), "%s at %d: no elbow jumps by itself but those known (tick and arm: %s)"
					% [name, far, ", ".join(PackedStringArray(fresh))])
			t.ok(gone.is_empty(), "%s at %d: take these off the known twitches, they are gone: %s"
					% [name, far, ", ".join(PackedStringArray(gone))])
		if name == "Back Heel":
			t.ok(turned <= BLADE_TURN, "%s: the blade turns %.0f degrees in a tick, %.0f at most"
					% [name, turned, BLADE_TURN])
		if DEPTH.has(name):
			t.ok(sunk <= DEPTH[name], "%s: the second arm is %.1f cm in the body, %.1f at most"
					% [name, sunk, DEPTH[name]])
	_leaf(t, strike, view)
	view.queue_free()
	MatchView.models = models


static func _leaf(t: RefCounted, strike: RefCounted, view: Node) -> void:
	var model: Node3D = view.model(0)
	for far: int in LEAF_TURN:
		model.reset()
		var draws: Array = ArmDraws.of(strike, "Falling Leaf", far)
		view.draw_between(draws[0][0], draws[0][0], 1.0)
		var last: float = 0.0
		var most: float = 0.0
		for draw: Array in draws:
			view.draw_between(draw[0], draw[1], 1.0)
			var ahead: Vector3 = model.retarget.rig.turned("UpperChest") * Vector3.RIGHT
			var now: float = atan2(-ahead.z, ahead.x)
			if int(draw[2]) >= 8 and int(draw[2]) <= 14:
				most = maxf(most, absf(rad_to_deg(angle_difference(last, now))))
			last = now
		t.ok(most <= LEAF_TURN[far], "Falling Leaf at %d: the chest turns %.1f degrees in a tick, %.0f at most"
				% [far, most, LEAF_TURN[far]])


static func _twitches(found: Dictionary, now: Array, last: Array, kick: bool, tick: int) -> void:
	for i: int in 2:
		var hand: int = 2 if kick and i == 0 else 3
		var step: float = 100.0 * (now[hand] as Vector3).distance_to(last[hand])
		if step < STILL and 100.0 * (now[i] as Vector3).distance_to(last[i]) - step >= BEYOND:
			found["%d %s" % [tick, "L" if i == 0 else "R"]] = true
