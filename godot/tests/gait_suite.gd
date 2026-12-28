# Walking legs, measured on the drawn body while real inputs move the fighters:
# steps a second, how far a planted foot slides and which way the feet go.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")

## The most a planted foot may move, in meters.
const SLIDE: float = 0.05
## A sole this close to the floor counts as planted.
const DOWN_AT: float = 0.045
## The furthest a foot may go in one tick while settling after a run.
const STEP_BACK: float = 0.17
## The least share of running ticks with a foot on the floor.
const GROUNDED: float = 0.4
## Draws between two ticks, as a faster screen does.
const BLENDS: Array[float] = [0.0, 0.5, 1.0]

var k := Kit.new()
var _view: MatchView
var _starts: int = 1


func run(t: Check) -> void:
	_view = MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_view)
	_view.build(k.rules)
	_cadence(t)
	_sidestep(t)
	_two_sidesteps(t)
	_dash(t)
	_run_into_sidestep(t)
	_starting_and_stopping(t)
	_memory(t)
	_view.free()


func _start(apart: int = 40000) -> void:
	k.reset()
	k.place(0, -apart >> 1, 0)
	k.place(1, apart >> 1, 0)
	# A tick number that does not follow on, so that nothing is remembered.
	k.state.tick = int(k.state.tick) + 1000 * _starts
	_starts += 1
	_view.observe(k.state)


# Plays one tick and draws it. Returns player 1's ankles in the world, per blend.
func _tick(word: int) -> Array:
	var older: Dictionary = k.state.duplicate(true)
	k.hold(word)
	_view.observe(k.state)
	var drawn: Array = []
	for blend: float in BLENDS:
		_view.draw_between(older, k.state, blend)
		var body: Node3D = _view._bodies[0]
		drawn.append([body.transform * body.ankle(0), body.transform * body.ankle(1)])
	return drawn


# Plays a word for some ticks. Counts plants and the worst slide of a foot that
# stayed on the floor, after ignoring the first ticks.
func _walk(word: int, ticks: int, skip: int) -> Dictionary:
	var plants: int = 0
	var worst: float = 0.0
	var anchor: Array = [null, null]
	var covered: float = 0.0
	var first: int = -1
	var last: int = -1
	var x: int = 0
	var z: int = 0
	var grounded: int = 0
	for i: int in ticks:
		var drawn: Array = _tick(word)
		if i >= skip:
			grounded += int(minf(drawn[2][0].y, drawn[2][1].y) <= DOWN_AT)
		for feet: Array in drawn:
			for foot: int in 2:
				var at: Vector3 = feet[foot]
				if at.y > DOWN_AT:
					anchor[foot] = null
					continue
				if anchor[foot] == null:
					anchor[foot] = at
					if i >= skip:
						plants += 1
						first = i if first < 0 else first
						last = i
				elif i >= skip:
					worst = maxf(worst, Vector2(at.x - anchor[foot].x, at.z - anchor[foot].z).length())
		if i == skip:
			x = k.fighter(0).x
			z = k.fighter(0).z
		elif i > skip:
			covered += Vector2(int(k.fighter(0).x) - x, int(k.fighter(0).z) - z).length() / Units.METER
			x = k.fighter(0).x
			z = k.fighter(0).z
	var steps: float = (plants - 1) * 60.0 / maxf(last - first, 1.0)
	var speed: float = covered * 60.0 / maxf(ticks - skip - 1, 1.0)
	return {"steps": steps, "slide": worst, "speed": speed,
			"down": float(grounded) / (ticks - skip)}


func _cadence(t: Check) -> void:
	# [name, word, distance apart, ticks, fewest and most steps a second]
	var rows: Array = [
			["toward", Kit.R, 160000, 100, 3.0, 3.4],
			["away", Kit.L, 20000, 100, 2.2, 2.9],
			["to one side", Kit.U, 100000, 120, 2.3, 3.2],
			["to the other", Kit.D, 100000, 120, 2.3, 3.2],
			["diagonally", Kit.U | Kit.R, 120000, 90, 2.4, 3.3],
			["circling close", Kit.U, 20000, 240, 2.3, 3.2]]
	var found: Dictionary = {}
	for row: Array in rows:
		_start(row[2])
		var walked: Dictionary = _walk(row[1], row[3], 30)
		found[row[0]] = walked
		print("Gait %s: %.2f steps/s while moving %.2f m/s, slide %.3f m, a foot down %.0f%%" % [row[0],
				walked.steps, walked.speed, walked.slide, walked.down * 100.0])
		t.ok(walked.down >= GROUNDED, "%s: a foot is down %.0f%% of the time" % [row[0],
				walked.down * 100.0])
		t.ok(walked.steps >= row[4] and walked.steps <= row[5],
				"%s: %.2f steps a second" % [row[0], walked.steps])
		t.ok(walked.slide <= SLIDE, "%s: a planted foot slides %.3f m" % [row[0], walked.slide])
	t.ok(found["away"].steps < found["toward"].steps
			and found["to one side"].steps < found["toward"].steps, "slower travel steps less often")


# A single sidestep: two footfalls, the leading one wide, and no sliding.
func _sidestep(t: Check) -> void:
	for case: Array in [[Kit.U, "one side"], [Kit.D, "the other"], [Kit.R, "forward"], [Kit.L, "back"]]:
		_start()
		var lifted: Array = [0, 0]
		var down: Array = [true, true]
		var worst: float = 0.0
		var anchor: Array = [null, null]
		for i: int in 40:
			for feet: Array in _tick(case[0] if i == 0 else 0):
				for foot: int in 2:
					var at: Vector3 = feet[foot]
					var on: bool = at.y <= DOWN_AT
					lifted[foot] += int(down[foot] and not on)
					down[foot] = on
					if not on:
						anchor[foot] = null
					elif anchor[foot] == null:
						anchor[foot] = at
					else:
						worst = maxf(worst, Vector2(at.x - anchor[foot].x, at.z - anchor[foot].z).length())
		t.equal([lifted, down], [[1, 1], [true, true]], "a step %s is two footfalls" % case[1])
		print("Gait sidestep %s: slide %.3f m" % [case[1], worst])
		t.ok(worst <= SLIDE, "a step %s slides %.3f m" % [case[1], worst])


# The trailing foot follows within the step, the second time as the first.
func _two_sidesteps(t: Check) -> void:
	_start()
	for step: int in 2:
		var from: Array = _tick(0)[2]
		var far: Array = [0.0, 0.0]
		var lifted: Array = [false, false]
		for i: int in 30:
			var feet: Array = _tick(Kit.U if i == 0 else 0)[2]
			if k.fighter(0).action in ["step", "dash"]:
				for foot: int in 2:
					lifted[foot] = lifted[foot] or (feet[foot] as Vector3).y > DOWN_AT
					var went: Vector3 = (feet[foot] as Vector3) - (from[foot] as Vector3)
					far[foot] = maxf(far[foot], Vector2(went.x, went.z).length())
		t.equal(lifted, [true, true], "both feet lift in sidestep %d in a row" % (step + 1))
		t.ok(far[0] > 0.8 and far[1] > 0.8, "and both go with the fighter, %s" % [far])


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


# A foot the run had in the air comes down as the sidestep begins: it neither
# hangs there nor drops in one tick.
func _run_into_sidestep(t: Check) -> void:
	var longest: int = 0
	var drop: float = 0.0
	for stop: int in range(30, 46):
		for side: int in [Kit.U, Kit.D]:
			_start(100000)
			for i: int in stop:
				_tick(Kit.R)
			var before: Array = _tick(0)[2]
			var hung: Array = [0, 0]
			for i: int in 20:
				var feet: Array = _tick(side if i == 0 else 0)[2]
				if i == 0:
					t.equal(k.fighter(0).action, "step", "running to a stop goes into a sidestep")
				for foot: int in 2:
					var now: Vector3 = feet[foot]
					var still: bool = now.y > DOWN_AT and now.distance_to(before[foot]) < 0.005
					hung[foot] = int(hung[foot]) + 1 if still else 0
					longest = maxi(longest, hung[foot])
					drop = maxf(drop, (before[foot] as Vector3).y - now.y)
				before = feet
	print("Gait run into sidestep: hangs %d ticks, drops at most %.3f m in a tick" % [longest, drop])
	t.ok(longest < 2, "no foot is left hanging in the air, %d ticks" % longest)
	t.ok(drop < 0.12, "nor drops to the floor at once, %.3f m" % drop)


func _starting_and_stopping(t: Check) -> void:
	_start(100000)
	var last: Array = _tick(0)[2]
	var at: int = k.fighter(0).x
	var worst: float = 0.0
	var slide: float = 0.0
	var anchor: Array = [null, null]
	var pace: float = float(k.rules.movement.run_toward_speed) / Units.METER
	for i: int in 70:
		var drawn: Array = _tick(Kit.R if i < 40 else 0)
		var body_moved: float = absf(int(k.fighter(0).x) - at) / Units.METER
		at = k.fighter(0).x
		for feet: Array in drawn:
			for foot: int in 2:
				var spot: Vector3 = feet[foot]
				if spot.y > DOWN_AT:
					anchor[foot] = null
				elif anchor[foot] == null:
					anchor[foot] = spot
				else:
					slide = maxf(slide, Vector2(spot.x - anchor[foot].x, spot.z - anchor[foot].z).length())
		# Once stopped, a foot goes back to its place no faster than a stroll.
		for foot: int in 2:
			if i >= 40 and body_moved < pace * 0.5:
				worst = maxf(worst, (drawn[2][foot] as Vector3).distance_to(last[foot]))
		last = drawn[2]
	print("Gait starting and stopping: slide %.3f m, a foot moves at most %.3f m a tick stopping" % [
			slide, worst])
	t.ok(slide <= SLIDE, "starting and stopping slides %.3f m" % slide)
	t.ok(worst > 0.0 and worst < STEP_BACK, "no foot snaps into the stance, %.3f m in a tick" % worst)
	t.ok(last[0].y <= DOWN_AT and last[1].y <= DOWN_AT, "and both feet end on the floor")


# The same tick drawn twice is the same picture, and a jump in time starts over.
func _memory(t: Check) -> void:
	_start(100000)
	for i: int in 25:
		_tick(Kit.R)
	var older: Dictionary = k.state.duplicate(true)
	k.hold(Kit.R)
	_view.draw_between(older, k.state, 0.5)
	var body: Node3D = _view._bodies[0]
	var first: Array = [body.ankle(0), body.ankle(1)]
	_view.draw_between(older, k.state, 0.5)
	t.equal([body.ankle(0), body.ankle(1)], first, "drawing a held state again leaves the feet where they were")
	var later: Dictionary = k.state.duplicate(true)
	later.tick = int(later.tick) + 100
	later.fighters[0].x = int(later.fighters[0].x) + 30000
	_view.draw_between(later, later, 1.0)
	t.ok(absf(body.ankle(0).x) < 0.3 and absf(body.ankle(1).x) < 0.3,
			"after a jump in time no planted foot is left behind")
