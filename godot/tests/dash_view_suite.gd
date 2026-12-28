# The dash as drawn: its stride, lean and sword, and how it is left.
extends "res://tests/gait_suite.gd"


func run(t: Check) -> void:
	_view = MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_view)
	_view.build(k.rules)
	_dash(t)
	_out_of_a_dash(t)
	_view.free()


# A tap leaves the floor, long and low, leaning into the movement with the sword
# behind it. Circling, on the same ticks, does none of that for long.
func _dash(t: Check) -> void:
	for side: int in [Kit.U, Kit.D]:
		var airborne: int = 0
		var widest: float = 0.0
		var seen: Array = []
		for held: bool in [false, true]:
			_start()
			var from: int = k.fighter(0).z
			for i: int in 18:
				var feet: Array = _tick(side if held or i == 0 else 0)[2]
				var body: Node3D = _view._bodies[0]
				var way: float = signf(int(k.fighter(0).z) - from)
				if not held:
					airborne += int(minf(feet[0].y, feet[1].y) > DOWN_AT)
					widest = maxf(widest, (feet[0] as Vector3).distance_to(feet[1]))
				if i == 11 or i == 17:
					var head: Vector3 = body.transform * (body._body.transform * body._hips.transform
							* body._spine.transform * body._head.transform).origin
					var tip: Vector3 = body.global_basis * body.blade_direction()
					seen.append([(head.z - int(k.fighter(0).z) / float(Units.METER)) * way, tip.z * way])
		print("Gait dash: off the floor %d ticks, stride %.2f m, lean and sword %s" % [airborne,
				widest, seen])
		t.ok(airborne >= 3, "both feet are off the floor for a moment, %d ticks" % airborne)
		t.ok(widest > 0.65, "a long stride, %.2f m" % widest)
		t.ok(seen[0][0] > 0.15 and seen[0][1] < -0.7, "leaning into it, sword behind: %s" % [seen[0]])
		t.ok(seen[1][1] > -0.5, "and the sword is back by the end: %s" % [seen[1]])
		t.ok(seen[0][0] > seen[2][0] + 0.1 and seen[0][1] < seen[2][1] - 0.4,
				"on tick 12 a still tells it from circling: %s against %s" % [seen[0], seen[2]])


# Leaving a dash, by an attack, Jump, a duck or a dash the other way, the sword
# goes on from where it was.
func _out_of_a_dash(t: Check) -> void:
	for case: Array in [["attack", InputWord.VERTICAL, 4], ["takeoff", Kit.J, 4],
			["duck", Kit.G | Kit.D, 10], ["a dash the other way", Kit.D, 15]]:
		_start()
		var body: Node3D = _view._bodies[0]
		var before: Vector3 = Vector3.ZERO
		var worst: float = 0.0
		var left: int = 0
		for tick: int in range(1, 24):
			var word: int = Kit.U if tick == 1 else (int(case[1]) if tick == int(case[2])
					or (case[0] == "duck" and tick > int(case[2])) else 0)
			var older: Dictionary = k.state.duplicate(true)
			k.hold(word)
			_view.observe(k.state)
			var now_in: Dictionary = k.fighter(0)
			var other_way: bool = case[0] == "a dash the other way" and tick >= int(case[2]) \
					and int(now_in.move) != int(older.fighters[0].move)
			if left == 0 and tick > 1 and (now_in.action != "dash" or other_way):
				left = tick
			for blend: float in BLENDS:
				_view.draw_between(older, k.state, blend)
				var now: Vector3 = body.global_basis * body.blade_direction()
				# The ticks in which the dash is left.
				var leaving: int = 15 if case[2] == 15 else 10
				if tick >= leaving and tick <= leaving + 2 and before != Vector3.ZERO:
					worst = maxf(worst, rad_to_deg(before.angle_to(now)))
				before = now
		var expected: int = 15 if case[2] == 15 else 10
		t.ok(left >= expected and left <= expected + 2,
				"into %s the dash is left where it is measured, on tick %d" % [case[0], left])
		print("Gait out of a dash into %s: the blade turns at most %.0f degrees a draw" % [case[0], worst])
		t.ok(worst < 40.0, "into %s the sword does not jump, %.0f degrees" % [case[0], worst])
