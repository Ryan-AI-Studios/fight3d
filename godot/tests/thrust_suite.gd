# A thrust reads as one: the point stays on the opponent from the first tick to
# the last live one, the hands go back and then straight forward, and its trail
# is a narrow streak.
extends RefCounted

const AttackPose := preload("res://view/attack_pose.gd")
const Thrust := preload("res://view/thrust_pose.gd")
const Loader := preload("res://data/loader.gd")
const Units := preload("res://view/units.gd")

## The most the point may be off the way to the opponent, in degrees.
const AIMED: float = 45.0


func run(t: RefCounted) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var height: float = float(rules.fighters[0].height) / Units.METER
	var chest := Vector3(2.0, height * AttackPose.CHEST, 0.0)
	var found: int = 0
	for name: String in rules.fighters[0].moves:
		var move: Dictionary = rules.fighters[0].moves[name]
		if not Thrust.is_thrust(move):
			continue
		found += 1
		var at: Vector3 = AttackPose.contact(move, height, chest)
		var off: float = 0.0
		var back: float = INF
		for tick: int in int(move.start) + int(move.live) - 1:
			var pose: Dictionary = AttackPose.at(move, float(tick), height, {}, chest)
			off = maxf(off, rad_to_deg((pose.blade as Vector3).angle_to(at - (pose.hand as Vector3))))
			back = minf(back, (pose.hand as Vector3).x)
		var struck: Dictionary = AttackPose.at(move, float(move.start) - 1.0, height, {}, chest)
		t.ok(off < AIMED, "%s: the point leaves the opponent by %.0f degrees" % [name, off])
		t.ok(back < 0.0 and (struck.hand as Vector3).x > 0.4,
				"%s: the hands go back beside the body and then forward" % name)
	t.equal(found, Thrust.THRUSTS.size(), "every thrust is in the move list")
	_streak(t)


func _streak(t: RefCounted) -> void:
	var scene: Node = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	var thrust: Array = scene.effects.call("_weapon_markers", 0, "Long Thrust")
	var cut: Array = scene.effects.call("_weapon_markers", 0, "Straight Cut")
	var width: float = (thrust[0] as Node3D).position.distance_to((thrust[1] as Node3D).position)
	t.ok(width < 0.1, "a thrust's trail is as narrow as its point")
	t.ok(cut != thrust, "a cut's trail spans the blade")
	scene.free()
