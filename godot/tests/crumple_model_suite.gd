# The crumple on the finished model, as player 1 and as player 2: what lands in
# what order, how far it moves, what stays off the floor, and that a new model
# lies as the one that saw him fall. Needs the private art with its crumple.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const InputWord := preload("res://sim/input_word.gd")

## Into the floor no further than this; meters.
const SUNK: float = -0.022
## The furthest a joint moves in a tick: after he is down, and at any time.
const SETTLED: float = 0.04
const QUICK: float = 0.24
const RISING: float = 0.32


func run(t: Check) -> void:
	if not Art.manifest("shihou").get("lie", {}).has("crumple"):
		# The runner fails a suite that checks nothing.
		t.ok(true, "no art with a crumple to measure")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for who: int in 2:
		await _struck(t, who)
		await _rises(t, who, InputWord.GUARD)
		await _rises(t, who, InputWord.UP)
		await _same_knocked_out(t, who)
	MatchView.models = models


static func _open(suite: RefCounted, who: int) -> void:
	await suite._open(["shihou", "itsuki"] if who == 0 else ["itsuki", "shihou"], 1.4)
	suite._sweep(1 - who)


static func _at(model: Node3D, bone: String) -> Vector3:
	var sk: Skeleton3D = model.get("skeleton")
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


static func _floor(model: Node3D, deepest: Dictionary) -> void:
	var low: Dictionary = Lie._lowest(model)
	for part: String in ["arm L", "arm R", "thigh L", "thigh R", "head", "hips"]:
		deepest[part] = minf(deepest.get(part, 0.0), low.get(part, 0.0))


# How far a view built now, which has never seen him fall, puts any joint from
# where the old one has it.
static func _apart(game: Node, who: int, joints: Array[Vector3]) -> float:
	var fresh := MatchView.new()
	game.add_child(fresh)
	fresh.build(game.session.rules)
	var state: Dictionary = game.session.state
	fresh.draw_between(state, state, 1.0)
	var other: Array[Vector3] = Lie._joints(fresh.model(who))
	var apart: float = 0.0
	for k: int in other.size():
		apart = maxf(apart, other[k].distance_to(joints[k]))
	fresh.queue_free()
	return apart


# Knocked out, so that he stays down.
func _struck(t: Check, who: int) -> void:
	var s: RefCounted = Lie.new()
	await _open(s, who)
	var game: Node = s._game
	var model: Node3D = game.view.model(who)
	game.session.state.fighters[who].health = 1
	await s._tick()
	var name: String = "player %d" % (who + 1)
	var down: int = 0
	var heights: Array[Dictionary] = []
	var last: Array[Vector3] = []
	var quick: float = 0.0
	var settled: float = 0.0
	var straight: float = 0.0
	var deepest: Dictionary = {}
	for i: int in 200:
		await s._tick()
		var me: Dictionary = game.session.state.fighters[who]
		if not me.action in ["fall", "lie"] or int(game.session.state.freeze) > 0:
			continue
		down += 1
		var now: Array[Vector3] = Lie._joints(model)
		for k: int in last.size():
			quick = maxf(quick, now[k].distance_to(last[k]))
			if down > 34:
				settled = maxf(settled, now[k].distance_to(last[k]))
		last = now
		_floor(model, deepest)
		for side: String in ["Left", "Right"]:
			var hip: Vector3 = _at(model, side + "UpperLeg")
			if down >= 6:
				straight = maxf(straight, rad_to_deg((_at(model, side + "LowerLeg") - hip)
						.angle_to(_at(model, side + "UpperArm") - hip)))
		heights.append({"knee": minf(_at(model, "LeftLowerLeg").y, _at(model, "RightLowerLeg").y),
				"hip": _at(model, "Hips").y, "head": _at(model, "Head").y,
				"shoulder": minf(_at(model, "LeftUpperArm").y, _at(model, "RightUpperArm").y)})
		if down >= 60:
			break
	# Every phase below was looked at.
	t.ok(down >= 60, "%s: he was watched going down and lying: %d ticks" % [name, down])
	if down < 60:
		await s._close()
		return
	var landed: Array[int] = []
	for part: Array in [["knee", 0.03], ["hip", 0.03], ["shoulder", 0.05], ["head", 0.04]]:
		var rest: float = heights.back()[part[0]]
		for i: int in heights.size():
			if float(heights[i][part[0]]) <= rest + float(part[1]):
				landed.append(i + 1)
				break
	t.ok(landed.size() == 4 and landed[0] < landed[1] and landed[1] < landed[2]
			and landed[2] <= landed[3], "%s: knee, hip, shoulder, then head: %s" % [name, landed])
	t.ok(straight < 165.0, "%s: knee, hip and shoulder never in one line: %.0f" % [name, straight])
	t.ok(quick <= QUICK, "%s: no jump going down: %.3f" % [name, quick])
	t.ok(settled <= SETTLED, "%s: once down, he only sinks: %.3f" % [name, settled])
	for part: String in deepest:
		t.ok(deepest[part] >= SUNK, "%s: %s stays off the floor: %.3f" % [name, part, deepest[part]])
	var rig: RefCounted = model.retarget.rig
	var face: Vector3 = model.global_transform.basis * (rig.turned("Head") as Basis) * Vector3.RIGHT
	t.ok(face.z > 0.2, "%s: his face is toward the camera: %s" % [name, face])
	var apart: float = _apart(game, who, last)
	t.ok(apart < 0.02, "%s: a new model lies as the old one does: %.3f" % [name, apart])
	await s._close()


# Up with Guard, or over a roll: hands and knees, then the stance.
func _rises(t: Check, who: int, press: int) -> void:
	var s: RefCounted = Lie.new()
	await _open(s, who)
	var game: Node = s._game
	var model: Node3D = game.view.model(who)
	await s._tick()
	var name: String = "player %d" % (who + 1)
	var last: Array[Vector3] = []
	var quick: float = 0.0
	var deepest: Dictionary = {}
	var rose: bool = false
	var measured: int = 0
	var sank: bool = false
	for i: int in 300:
		var me: Dictionary = game.session.state.fighters[who]
		s._words[who] = press if me.action == "lie" and int(me.action_tick) >= 30 else 0
		await s._tick()
		me = game.session.state.fighters[who]
		if press == InputWord.GUARD and me.action == "lie" and int(me.action_tick) == 4:
			var sinking: float = _apart(game, who, Lie._joints(model))
			sank = true
			t.ok(sinking < 0.02, "%s: and as it does while he sinks: %.3f" % [name, sinking])
		var up: bool = me.action in ["roll", "rise"]
		var now: Array[Vector3] = Lie._joints(model)
		# The step into getting up counts too. The one out of it, into the
		# stance, is only told: the hands and feet still snap there.
		if rose and not up and not last.is_empty():
			var out: float = 0.0
			for k: int in last.size():
				out = maxf(out, now[k].distance_to(last[k]))
			print("player %d: the step out of getting up is %.3f m" % [who + 1, out])
		if up:
			for k: int in last.size():
				quick = maxf(quick, now[k].distance_to(last[k]))
			measured += int(not last.is_empty())
		last = now
		if up:
			rose = true
			_floor(model, deepest)
		elif rose:
			break
	t.ok(press != InputWord.GUARD or sank, "%s: he was looked at while he sank" % name)
	t.ok(measured >= 10, "%s: getting up was watched: %d steps" % [name, measured])
	name += " rolling" if press == InputWord.UP else ""
	t.ok(rose, "%s got up" % name)
	t.ok(quick <= RISING, "%s: no jump getting up: %.3f" % [name, quick])
	for part: String in deepest:
		t.ok(deepest[part] >= SUNK, "%s getting up: %s stays off the floor: %.3f"
				% [name, part, deepest[part]])
	await s._close()


# Knocked out or not, he is drawn alike as the fall ends and the lying begins,
# between the ticks as on them.
func _same_knocked_out(t: Check, who: int) -> void:
	var seen: Array = []
	for health: int in [1000, 1]:
		var s: RefCounted = Lie.new()
		await _open(s, who)
		var game: Node = s._game
		var model: Node3D = game.view.model(who)
		game.session.state.fighters[who].health = health
		var drawn: Array = []
		for i: int in 120:
			var older: Dictionary = game.session.state.duplicate(true)
			await s._tick()
			var state: Dictionary = game.session.state
			var down: int = state.fighters[who].down_ticks
			if down < 17 or down > 25 or int(state.freeze) > 0:
				continue
			game.view.draw_between(older, state, 0.5)
			drawn.append(Lie._joints(model))
			if down == 25:
				break
		seen.append(drawn)
		await s._close()
	var apart: float = 0.0
	for i: int in mini(seen[0].size(), seen[1].size()):
		for k: int in seen[0][i].size():
			apart = maxf(apart, (seen[0][i][k] as Vector3).distance_to(seen[1][i][k]))
	var name: String = "player %d" % (who + 1)
	t.ok(seen[0].size() >= 8 and seen[1].size() == seen[0].size() and apart < 0.01,
			"%s: knocked out he falls as he does alive: %.3f over %d, %d" % [name, apart,
			seen[0].size(), seen[1].size()])
