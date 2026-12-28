# The model's step into a far blow: never sudden, no sliding foot, and nothing
# toward one who is behind. No art is needed.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lunge := preload("res://view/model/lunge.gd")


func run(t: Check) -> void:
	_lunge(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


func _lunge(t: Check) -> void:
	var thrust: Dictionary = {"name": "Long Thrust", "start": 18, "live": 3, "total": 46}
	var far := Vector3(2.5, 1.0, 0.0)
	# Alone, cut short on tick 17, and followed by another on tick 17.
	var alone: Array = []
	var cut: Array = []
	var chained: Array = []
	for tick: int in 70:
		alone.append([thrust, mini(tick, 45), far])
		cut.append([thrust, tick, far] if tick < 17 else [{}, 0, Vector3.INF])
		chained.append([thrust, tick, far] if tick < 17 else [thrust, mini(tick - 17, 45), far])
	var runs: Dictionary = {"alone": alone, "cut short": cut, "chained": chained}
	for name: String in runs:
		var found: Dictionary = _stepped(runs[name])
		if name == "alone":
			t.ok(found.reached > 0.7, "a far thrust steps in")
		t.ok(found.hips <= 0.12, "%s: the hips gain at most 12 cm in a tick, not %.2f" % [name, found.hips])
		t.ok(found.slid == 0.0, "%s: no foot slides along the floor" % name)
		t.ok(found.end < 0.01, "%s: and steps back again" % name)
	var lunge := Lunge.new()
	lunge.at(thrust, 17.0, Vector3(1.2, 1.0, 0.0), 17.0)
	t.ok(lunge.hand_out(Vector3(0.4, 1.0, 0.0), Vector3.RIGHT, 1.0) < 0.1,
			"the hand stays back where the blade already meets the body")
	# An opponent run up to in the wind-up is not stepped into as one far off.
	lunge = Lunge.new()
	for tick: int in 18:
		lunge.at(thrust, float(tick), Vector3(lerpf(2.5, 1.1, tick / 17.0), 1.0, 0.0), float(tick))
	t.ok(lunge.hips < 0.1, "the step follows an opponent closed on in the wind-up")
	lunge = Lunge.new()
	for tick: int in 18:
		lunge.at(thrust, float(tick), Vector3(-2.5, 1.0, 0.0), float(tick))
	t.ok(lunge.hips == 0.0, "nothing lunges at one who is behind")
	lunge.at({"name": "Storm Lunge", "start": 18, "live": 3, "total": 46}, 17.0, Vector3(2.5, 1.0, 0.0), 18.0)
	lunge.reset()
	t.ok(not lunge.one_handed and lunge.hand_out(Vector3.ZERO, Vector3.RIGHT, 1.0) == 1.0,
			"a reset lunge keeps nothing of the last one")


# Plays [move, attack tick, contact] a tick each and measures the stand-in's steps.
func _stepped(ticks: Array) -> Dictionary:
	var lunge := Lunge.new()
	var was: Dictionary = {}
	var found: Dictionary = {"reached": 0.0, "hips": 0.0, "slid": 0.0, "end": 0.0}
	# Where each foot came to the floor, to see it creep from there.
	var down: Array = [INF, INF]
	for clock: int in ticks.size():
		lunge.at(ticks[clock][0], float(ticks[clock][1]), ticks[clock][2], float(clock))
		var joints: Dictionary = _stance()
		lunge.into(joints)
		var now: Dictionary = {"hips": (joints.hips as Transform3D).origin, "feet": joints.ankles}
		found.reached = maxf(found.reached, (now.hips as Vector3).x)
		found.end = (now.hips as Vector3).x
		if not was.is_empty():
			found.hips = maxf(found.hips, absf((now.hips as Vector3).x - (was.hips as Vector3).x))
			for i: int in 2:
				var from: Vector3 = was.feet[i]
				var to: Vector3 = now.feet[i]
				# A foot that goes anywhere is off the floor on the way.
				if to.y >= 0.02:
					down[i] = INF
				elif down[i] == INF:
					down[i] = to.x if from.y < 0.02 else INF
					if absf(to.x - from.x) > 0.02 and from.y < 0.02:
						found.slid = maxf(found.slid, absf(to.x - from.x))
				else:
					var crept: float = absf(to.x - float(down[i]))
					if crept > 0.02:
						found.slid = maxf(found.slid, crept)
		was = now
	return found


func _stance() -> Dictionary:
	var at := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0))
	return {"hips": at, "trunk": at, "head": at, "sword": at, "off_hand": Vector3.ZERO,
			"ankles": [Vector3(-0.2, 0.0, -0.1), Vector3(0.3, 0.0, 0.1)],
			"knees": [Vector3.ZERO, Vector3.ZERO], "legs": [Vector3.ZERO, Vector3.ZERO]}
