# A throw drawn from tables: both bodies bend in the spine and at the joints,
# the thrower goes low and turns his hips first, they touch where one carries
# the other, no weapon goes into a body, the thrown one's back lands with the
# slam, and time gone back draws the same. The measuring needs the private art.
extends RefCounted

const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Throws := preload("res://sim/throws.gd")
const Intent := preload("res://sim/intent.gd")
const Keys := preload("res://view/model/throw_keys.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")

const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
## [from, to, how thick] of a body's parts.
const BODY: Array = [["Hips", "Chest", 0.12], ["Chest", "Neck", 0.12], ["Neck", "Head", 0.08],
		["LeftUpperLeg", "LeftLowerLeg", 0.07], ["RightUpperLeg", "RightLowerLeg", 0.07],
		["LeftLowerLeg", "LeftFoot", 0.045], ["RightLowerLeg", "RightFoot", 0.045]]


func run(t: RefCounted) -> void:
	var before: float = 0.0
	var turning: bool = true
	for count: int in 45:
		var turn: float = Keys.at(Keys.SETS.itsuki_back.THROWN, "turn", count)
		turning = turning and turn >= before - 0.001
		before = turn
	t.ok(turning and is_equal_approx(before, 270.0), "the thrown one turns one way, onto his back")
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		return
	var models: bool = MatchView.models
	MatchView.models = true
	await _back(t)
	MatchView.models = models


static func _at(game: Node, i: int, bone: String) -> Vector3:
	var skeleton: Skeleton3D = game.view.model(i).get("skeleton")
	return skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)


static func _bones(game: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in 2:
		for bone: String in TRUNK:
			out.append(_at(game, i, bone))
		for side: String in ["Left", "Right"]:
			for bone: String in ["LowerArm", "Hand", "LowerLeg", "Foot"]:
				out.append(_at(game, i, side + bone))
	return out


static func _far(a: Array[Vector3], b: Array[Vector3]) -> float:
	var most: float = 0.0
	for i: int in a.size():
		most = maxf(most, a[i].distance_to(b[i]))
	return most


static func _bend(game: Node, i: int, a: String, b: String, c: String) -> float:
	return rad_to_deg((_at(game, i, b) - _at(game, i, a)).angle_to(_at(game, i, c) - _at(game, i, b)))


# How near fighter 0's blade comes to either one's shins.
static func _shins(game: Node) -> float:
	var model: Node3D = game.view.model(0)
	var sword: RefCounted = model.get("retarget")
	var near: float = INF
	for i: int in 2:
		for side: String in ["Left", "Right"]:
			var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
					model.to_global(sword.grip), model.to_global(sword.point),
					_at(game, i, side + "LowerLeg"), _at(game, i, side + "Foot"))
			near = minf(near, closest[0].distance_to(closest[1]) - 0.045)
	return near


# The thrower's left hand from the upper arm it pulls.
static func _pull(game: Node) -> float:
	var arm: Vector3 = _at(game, 1, "RightUpperArm").lerp(_at(game, 1, "RightLowerArm"), 0.4)
	return _at(game, 0, "LeftHand").distance_to(arm)


static func _turned(game: Node, i: int, left: String, right: String) -> float:
	var line: Vector3 = _at(game, i, right) - _at(game, i, left)
	return rad_to_deg(Vector2(0.0, 1.0).angle_to(Vector2(line.x, line.z)))


# How far apart the two bodies' trunks and legs are at the nearest; under 0 is into.
static func _gap(game: Node) -> float:
	var gap: float = INF
	for one: Array in BODY:
		for two: Array in BODY:
			var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
					_at(game, 0, one[0]), _at(game, 0, one[1]),
					_at(game, 1, two[0]), _at(game, 1, two[1]))
			gap = minf(gap, near[0].distance_to(near[1]) - float(one[2]) - float(two[2]))
	return gap


# How near fighter i's weapon comes to the other's trunk and head.
static func _weapon(game: Node, i: int) -> float:
	var model: Node3D = game.view.model(i)
	var retarget: RefCounted = model.get("retarget")
	var held: Transform3D = HeldWeapon.of(retarget)
	var ends: Array = [held.origin - held.basis.y * 0.8, held.origin + held.basis.y * 0.8] \
			if retarget.has_method("grow") else [retarget.grip, retarget.point]
	var near: float = INF
	for part: Array in BODY.slice(0, 3):
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				model.to_global(ends[0]), model.to_global(ends[1]),
				_at(game, 1 - i, part[0]), _at(game, 1 - i, part[1]))
		near = minf(near, closest[0].distance_to(closest[1]) - float(part[2]))
	return near


func _back(t: RefCounted) -> void:
	var s: RefCounted = Lie.new()
	await s._open(["itsuki", "shihou"], 0.9)
	var game: Node = s._game
	var f: Array = game.session.state.fighters
	f[0].buffers[Throws.BUTTON] = 1
	f[0].aimed[Throws.BUTTON] = Intent.AWAY
	var standing: float = _at(game, 0, "Hips").y
	Throws.try_start(f[0], f[1])
	# Per tick after the grab, by the count the tables go by.
	var seen: Dictionary = {}
	var still: float = 0.0
	var last: Array[Vector3] = []
	var jump: float = 0.0
	var kept: Array = []
	for i: int in 90:
		var older: Dictionary = game.session.state.duplicate(true)
		await s._tick()
		var state: Dictionary = game.session.state
		var a: Dictionary = state.fighters[0]
		var b: Dictionary = state.fighters[1]
		if not (a.action in [Throws.HOLD, Throws.TOSS] or b.action == "lie"):
			continue
		if b.action == "lie" and int(b.action_tick) > 12:
			break
		var bones: Array[Vector3] = _bones(game)
		var frozen: bool = int(state.freeze) > 0
		if frozen and int(older.freeze) > 0:
			still = maxf(still, _far(bones, last))
		var count: int = int(a.action_tick) if a.action == Throws.HOLD else (int(Keys.TOSS)
				+ int(a.action_tick) if a.action == Throws.TOSS else int(Keys.END) + int(b.action_tick))
		if frozen:
			count = int(Keys.TOSS)
		# From the last of the toss into the lie nothing jumps.
		elif count >= int(Keys.LANDS) and not last.is_empty():
			jump = maxf(jump, _far(bones, last))
		last = bones
		var spine: Array[float] = []
		for k: int in range(1, TRUNK.size() - 1):
			spine.append(_bend(game, 1, TRUNK[k - 1], TRUNK[k], TRUNK[k + 1]))
		var chest: Vector3 = _at(game, 1, "UpperChest")
		seen[count] = {"spine": spine,
				"line": rad_to_deg((chest - _at(game, 1, "Hips")).angle_to(_at(game, 1, "Head") - chest)),
				"knees": [_bend(game, 1, "LeftUpperLeg", "LeftLowerLeg", "LeftFoot"),
						_bend(game, 1, "RightUpperLeg", "RightLowerLeg", "RightFoot")],
				"low": _at(game, 0, "Hips").y,
				"hips": _turned(game, 0, "LeftUpperLeg", "RightUpperLeg"),
				"chest": _turned(game, 0, "LeftUpperArm", "RightUpperArm"),
				"gap": _gap(game), "sword": _weapon(game, 0), "staff": _weapon(game, 1),
				"back": chest.y, "head": _at(game, 1, "Head").y,
				"toes": maxf(_at(game, 1, "LeftToes").y, _at(game, 1, "RightToes").y),
				"lifted": _at(game, 1, "Hips").y,
				"heads": _at(game, 0, "Head").distance_to(_at(game, 1, "Head")),
				"shins": _shins(game), "pull": _pull(game)}
		if a.action == Throws.TOSS and int(a.action_tick) in [6, 9] and not frozen:
			kept.append([older, state.duplicate(true), bones])
	# Time gone back: the same two states, drawn again.
	var again: float = 0.0
	for one: Array in kept:
		for pass_over: int in 2:
			game.view.observe(one[1])
			game.view.draw_between(one[0], one[1], 1.0)
		again = maxf(again, _far(_bones(game), one[2]))
	await s._close()
	_judge(t, seen, standing, still, jump, again)
	_weight(t, seen)


func _judge(t: RefCounted, seen: Dictionary, standing: float, still: float, jump: float,
		again: float) -> void:
	t.ok(seen.has(int(Keys.LANDS)) and seen.has(int(Keys.END) + 6), "the throw is seen through")
	var most: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var straight: int = 0
	var worst: int = 0
	var knees: float = INF
	var apart: float = 0.0
	var low: float = INF
	var gap: float = -INF
	var into: float = INF
	var sword: float = INF
	var staff: float = INF
	var counted: int = 0
	var hips_at: int = 99
	var chest_at: int = 99
	for count: int in range(1, int(Keys.LANDS) + 1):
		if not seen.has(count):
			continue
		var now: Dictionary = seen[count]
		for k: int in 4:
			most[k] = maxf(most[k], now.spine[k])
		low = minf(low, now.low)
		if absf(now.hips) > 90.0:
			hips_at = mini(hips_at, count)
		if absf(now.chest) > 90.0:
			chest_at = mini(chest_at, count)
		sword = minf(sword, now.sword)
		staff = minf(staff, now.staff)
		if count >= 4:
			counted += 1
			straight = straight + 1 if now.line < 6.0 else 0
			worst = maxi(worst, straight)
			knees = minf(knees, minf(now.knees[0], now.knees[1]))
			apart += absf(float(now.knees[0]) - float(now.knees[1]))
		# While he is carried: from the loading until he is over.
		if count >= int(Keys.TOSS) and count <= int(Keys.TOSS) + 6:
			gap = maxf(gap, now.gap)
			into = minf(into, now.gap)
	var turns: String = "%.0f %.0f %.0f %.0f" % most
	t.ok(minf(most[0], minf(most[1], most[2])) >= 8.0, "each joint of the back bends: " + turns)
	t.ok(worst <= 2, "no straight back for more than two ticks: %d" % worst)
	t.ok(knees >= 15.0 and apart / counted >= 5.0,
			"knees soft and unlike: least %.0f, apart %.0f" % [knees, apart / counted])
	t.ok(standing - low >= 0.12, "the thrower goes low: %.2f m" % (standing - low))
	t.ok(hips_at < chest_at, "hips turn before the chest: %d, %d" % [hips_at, chest_at])
	t.ok(gap <= 0.03, "they touch while he is carried: %.2f m apart at most" % gap)
	t.ok(into >= -0.07, "neither goes through the other: %.2f m" % into)
	t.ok(sword >= -0.01, "the sword stays out of him: %.2f m" % sword)
	t.ok(staff >= -0.03, "the staff stays out of the thrower: %.2f m" % staff)
	var early: float = seen[int(Keys.LANDS) - 2].back
	t.ok(early >= 0.4 and float(seen[int(Keys.LANDS)].back) <= 0.3,
			"his back lands with the slam: %.2f m before it, %.2f on it"
			% [early, seen[int(Keys.LANDS)].back])
	for count: int in range(int(Keys.LANDS) - 6, int(Keys.LANDS) + 1):
		if float(seen[count].head) < 0.35:
			t.ok(float(seen[count].head) >= float(seen[count].back) - 0.05,
					"the head does not strike first, at %d" % count)
	t.ok(still < 0.001, "nothing moves while the blow holds: %.3f m" % still)
	t.ok(jump <= 0.18, "no jump into lying: %.3f m a tick" % jump)
	t.ok(again < 0.001, "drawn again after time goes back, the same: %.3f m" % again)


# The load and the drive, the two heads, the pulling hand and the way down.
func _weight(t: RefCounted, seen: Dictionary) -> void:
	var toes: float = -INF
	var heads: float = INF
	var shins: float = INF
	var pull: float = -INF
	var sword: float = INF
	var rise: float = 0.0
	var drop: float = 0.0
	for count: int in range(1, int(Keys.END) + 7):
		if not seen.has(count):
			continue
		var now: Dictionary = seen[count]
		sword = minf(sword, now.sword)
		if count <= int(Keys.TOSS):
			toes = maxf(toes, now.toes)
		if count >= 10 and count <= 15:
			heads = minf(heads, now.heads)
			shins = minf(shins, now.shins)
		if count >= 8 and count <= 18:
			pull = maxf(pull, now.pull)
		if seen.has(count - 1) and count > int(Keys.TOSS) and count <= int(Keys.END):
			rise = maxf(rise, float(now.lifted) - float(seen[count - 1].lifted))
			drop = maxf(drop, float(seen[count - 1].lifted) - float(now.lifted))
	var loaded: Dictionary = seen[int(Keys.TOSS)]
	t.ok(toes <= 0.06, "his toes stay on the floor while he is loaded: %.2f m" % toes)
	t.ok(loaded.low < loaded.lifted, "the thrower's hips are under his: %.2f, %.2f"
			% [loaded.low, loaded.lifted])
	t.ok(rise <= 0.18 and drop <= 0.24, "lifted and let down over ticks: %.2f up, %.2f down"
			% [rise, drop])
	t.ok(heads >= 0.14, "the two heads pass each other: %.2f m" % heads)
	t.ok(shins >= 0.0, "the sword stays out of their shins: %.2f m" % shins)
	t.ok(sword >= -0.01, "the sword stays out of him to the end: %.2f m" % sword)
	t.ok(pull <= 0.22, "the free hand is at the arm it pulls: %.2f m" % pull)
