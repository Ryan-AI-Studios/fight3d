# Every kick from standing to standing, played by real inputs and drawn as a
# match draws it: no joint jumps between two neighbouring ticks.
extends RefCounted

const KickSweep := preload("res://view/kick_sweep.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const KickPose := preload("res://view/kick_pose.gd")
const Check := preload("res://tests/check.gd")
const Units := preload("res://view/units.gd")
const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const InputWord := preload("res://sim/input_word.gd")

const K: int = InputWord.KICK
## Each kick: what is held beforehand, and the press that starts it.
const KICKS: Dictionary = {
	"Heel": [[], K],
	"Back Heel": [[], Kit.L | K],
	"Gate Kick": [[], Kit.R | K],
	"Ankle Tap": [[], Kit.D | K],
	"Flying Knee": [[], Kit.U | K],
	"Slide": [[[Kit.R, 24]], Kit.R | K],
	"Air Kick": [[[Kit.J, 1], [Kit.G, 6]], K],
}
## The most each may move in one tick, meters, on top of what the fighter itself
## travels: hips and the standing leg settle, the striking leg whips.
const MOST: Dictionary = {"hips": 0.12, "head": 0.2, "standing": 0.21, "kicking": 0.38}

## An ankle below this has its sole under the floor.
const SUNK: float = 0.02

var k := Kit.new()
var _view: MatchView
var _starts: int = 1


func run(t: Check) -> void:
	_view = MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_view)
	_view.build(k.rules)
	for name: String in KICKS:
		_smooth(t, name)
	_aimed_in_a_match(t)
	_knee_lands(t)
	_sweep_order(t)
	_view.free()


# However short the wind-up, a sweep's poses come in order.
func _sweep_order(t: Check) -> void:
	var ready: Dictionary = KickPose._ready_stance(AttackPose.guard(1.75))
	for start: int in [1, 2, 3, 4, 8, 30]:
		var times: Array = KickSweep.track(ready, maxf(start - 5.0, floorf(start * 0.5)), start,
				start + 3.0, 20.0).map(func(key: Array) -> float: return key[0])
		var sorted: Array = times.duplicate()
		sorted.sort()
		t.equal(times, sorted, "a sweep starting on %d keeps its poses in order" % start)


# A flying knee at a close opponent is aimed at them all the way down, between
# ticks too, without the body jumping as the rules drop it.
func _knee_lands(t: Check) -> void:
	k.reset()
	k.place(0, -6000, 0)
	k.place(1, 6000, 0)
	k.state.tick = 1000 * _starts
	_starts += 1
	_view.observe(k.state)
	k.hold(Kit.U | K)
	var body: Node3D = _view._bodies[0]
	var last: float = INF
	var worst: float = 0.0
	var checked: int = 0
	for i: int in 60:
		var older: Dictionary = k.state.duplicate(true)
		k.hold(0)
		_view.observe(k.state)
		for blend: float in [0.1, 0.5, 0.9]:
			_view.draw_between(older, k.state, blend)
			var hips: float = body.position.y + (body._body.transform * body._hips.position).y
			if int(k.fighter(0).attack_tick) >= 20 and last != INF:
				worst = maxf(worst, absf(hips - last))
				checked += 1
			last = hips
	t.ok(checked > 20, "the landing was drawn, %d times" % checked)
	t.ok(worst < 0.09, "the hips of a landing knee move %.3f m between draws" % worst)


# Drawn by the match's own view: a kick from the air points at an opponent who
# is close, and less steeply at one who is far.
func _aimed_in_a_match(t: Check) -> void:
	var near: float = _air_kick_foot(1.2)
	var far: float = _air_kick_foot(6.0)
	var head: float = float(k.rules.fighters[1].height) / Units.METER
	print("Air Kick in a match: foot at %.2f m from 1.2 m away, %.2f m from 6 m" % [near, far])
	t.ok(near < head - 0.1, "close by, the foot comes below the head, %.2f m" % near)
	t.ok(far > near + 0.1, "farther off the leg points less steeply, %.2f m" % far)


# Jumps at an opponent this far off, kicks, and returns the foot's height in the
# world on the first tick that hits.
func _air_kick_foot(apart: float) -> float:
	k.reset()
	k.place(0, roundi(-apart * 5000.0), 0)
	k.place(1, roundi(apart * 5000.0), 0)
	k.state.tick = 1000 * _starts
	_starts += 1
	_view.observe(k.state)
	k.hold(Kit.J)
	k.hold(Kit.G, 0, 8)
	var older: Dictionary = k.state.duplicate(true)
	k.hold(K)
	var start: int = k.rules.fighters[0].moves["Air Kick"].start
	while k.fighter(0).attack == "Air Kick" and int(k.fighter(0).attack_tick) < start:
		older = k.state.duplicate(true)
		k.hold(0)
	_view.observe(k.state)
	_view.draw_between(older, k.state, 1.0)
	var body: Node3D = _view._bodies[0]
	return (body.transform * body.ankle(1)).y


# Player 1's joints, from its own spot on the floor.
func _draw(older: Dictionary) -> Dictionary:
	_view.observe(k.state)
	_view.draw_between(older, k.state, 1.0)
	var body: Node3D = _view._bodies[0]
	var hips: Vector3 = body.position + body.basis * (body._body.transform * body._hips.position)
	var head: Vector3 = body.position + body.basis * (body._body.transform * body._hips.transform
			* body._spine.transform * Vector3(0.0, 0.75, 0.0))
	var joints: Dictionary = {"hips": [hips], "head": [head], "standing": [], "kicking": []}
	for i: int in 2:
		for point: Vector3 in [body.knee(i), body.ankle(i)]:
			joints["kicking" if i == 1 else "standing"].append(body.transform * point)
	return joints


func _smooth(t: Check, name: String) -> void:
	k.reset()
	# Far enough apart that nothing lands, so no freeze holds the picture.
	k.place(0, -60000, 0)
	k.place(1, 60000, 0)
	k.state.tick = 1000 * _starts
	_starts += 1
	_view.observe(k.state)
	var steps: Array = []
	for part: Array in KICKS[name][0]:
		for i: int in part[1]:
			steps.append(part[0])
	steps = [0, 0, 0] + steps + [KICKS[name][1]]
	for i: int in 70:
		steps.append(0)
	var last: Dictionary = {}
	var began: int = -1
	var from := Vector3.ZERO
	var worst: Dictionary = {}
	var seen: bool = false
	var lowest: float = INF
	for i: int in steps.size():
		var older: Dictionary = k.state.duplicate(true)
		k.hold(steps[i])
		seen = seen or k.fighter(0).attack == name
		var joints: Dictionary = _draw(older)
		for leg: String in ["standing", "kicking"]:
			lowest = minf(lowest, joints[leg][1].y)
		var at: Vector3 = _view._bodies[0].position
		# Only the kick itself and the tick into and out of it.
		var playing: bool = k.fighter(0).attack == name
		if playing and began < 0:
			began = i
		if playing or older.fighters[0].attack == name:
			var travel := Vector3(at.x - from.x, at.y - from.y if older.fighters[0].action == "air" else 0.0,
					at.z - from.z)
			for key: String in joints:
				for n: int in joints[key].size():
					var moved: float = (joints[key][n] - last[key][n] - travel).length()
					if moved > float(worst.get(key, [0.0, 0])[0]):
						worst[key] = [moved, i - began]
		last = joints
		from = at
	t.ok(seen, "%s was played" % name)
	t.ok(lowest > SUNK, "%s keeps both feet above the floor, %.3f m" % [name, lowest])
	var line: Array[String] = []
	for key: String in MOST:
		line.append("%s %.2f at %d" % [key, worst[key][0], worst[key][1]])
		t.ok(worst[key][0] <= MOST[key], "%s: %s moves %.2f m in a tick" % [name, key, worst[key][0]])
	print("Motion %s: %s" % [name, ", ".join(line)])
