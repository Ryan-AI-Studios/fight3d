# A fighter gets up as a body with weight would: at every tick its middle is
# over something that is on the floor, he is never a straight board, and the
# foot he draws in stays where it is put. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")

## A bone this low holds him up, in meters: a seat, foot, knee, hand or back.
const DOWN: Dictionary = {"Hips": 0.3, "LeftFoot": 0.2, "RightFoot": 0.2, "LeftLowerLeg": 0.18,
		"RightLowerLeg": 0.18, "LeftHand": 0.16, "RightHand": 0.16, "UpperChest": 0.3}
## How far past the outline round them the middle may be: a foot's or a seat's own size.
const MARGIN: float = 0.14
## Off upright by more than this, the thigh and the trunk make no straight line.
const LEANING: float = 30.0
const BENT: float = 15.0
## The planted foot, from this tick of getting up, in meters a tick.
const PLANTED: int = 6
const SLID: float = 0.03
## The staff turns no further than this in a tick, in degrees, from getting up
## into the first ticks of standing.
const TURNED: float = 25.0
## The ticks of the staff's get-up in which the free hand carries, palm down.
const CARRIES := Vector2i(6, 9)


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for way: Array in [["shihou", "itsuki", "Skyhook"], ["itsuki", "shihou", "Rising Moon"]]:
		await _ways(t, way)
	MatchView.models = models


func _ways(t: Check, way: Array) -> void:
	for roll: int in [-1, 4, 30]:
		var found: Dictionary = await rise([way[0], way[1]], way[2], roll)
		var label: String = way[1] + (", not rolled" if roll < 0 else ", rolled at %d" % roll)
		t.ok(found.ticks >= 12, "%s: got up over %d ticks" % [label, found.ticks])
		t.equal(found.rolled, roll >= 0, "%s: whether he rolled" % label)
		t.ok(found.over.is_empty(), "%s: its middle is over what holds it, but %s" % [label, found.over])
		t.ok(found.board.is_empty(), "%s: never a leaning board, but %s" % [label, found.board])
		t.ok(found.slid <= SLID, "%s: the planted foot moves %.3f m a tick" % [label, found.slid])
		t.ok(found.turned.is_empty(), "%s: no jump of the staff, but degrees %s" % [label, found.turned])
		t.ok(found.palm.is_empty(), "%s: the palm that carries him is down, but %s" % [label, found.palm])


## The second fighter's way up after the blow: the ticks seen, the ticks its
## middle was over nothing or it was a board, and how far the left foot went in
## one tick once planted. roll is the tick of lying to roll at, or -1.
static func rise(names: Array, blow: String, roll: int) -> Dictionary:
	var s: RefCounted = Lie.new()
	await s._open(names, 1.3)
	var game: Node = s._game
	var fighters: Array = game.session.state.fighters
	Attacks.begin(fighters[0], fighters[1], blow, true)
	var found: Dictionary = {"ticks": 0, "over": [], "board": [], "slid": 0.0, "rolled": false,
			"turned": [], "palm": []}
	var way := Vector3.ZERO
	var foot: Variant = null
	var up: bool = false
	for i: int in 320:
		var me: Dictionary = game.session.state.fighters[1]
		s._words[1] = InputWord.UP if roll >= 0 and me.action == Reactions.LIE \
				and int(me.action_tick) >= roll else 0
		await s._tick()
		me = game.session.state.fighters[1]
		found.rolled = found.rolled or me.action == Reactions.ROLL
		var retarget: RefCounted = game.view.model(1).get("retarget")
		if retarget.has_method("grow") and (me.action == Reactions.RISE
				or up and me.action == "idle" and me.action_tick <= 6):
			var now: Vector3 = retarget.staff.basis.y.normalized()
			if way != Vector3.ZERO:
				var degrees: float = rad_to_deg(now.angle_to(way))
				if degrees > TURNED:
					found.turned.append("%.0f at %s %d" % [degrees, me.action, me.action_tick])
			way = now
			var tick_now: int = me.action_tick
			if me.action == Reactions.RISE and tick_now >= CARRIES.x and tick_now <= CARRIES.y:
				# Down, the thumb's side of a left hand's fingers says.
				var wrist: Vector3 = retarget.rig.at("LeftHand")
				var palm: Vector3 = (retarget.rig.at("LeftMiddleProximal") - wrist) \
						.cross(retarget.rig.at("LeftThumbProximal") - wrist).normalized()
				if palm.y > -0.8:
					found.palm.append("%.1f at %d" % [palm.y, tick_now])
		if me.action != Reactions.RISE:
			if up and (me.action != "idle" or me.action_tick >= 6):
				break
			continue
		up = true
		found.ticks += 1
		var skeleton: Skeleton3D = game.view.model(1).get("skeleton")
		var at: Callable = func(bone: String) -> Vector3: return skeleton.global_transform \
				* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
		var tick: int = me.action_tick
		var middle: Vector3 = ((at.call("Hips") as Vector3) + (at.call("UpperChest") as Vector3)) * 0.5
		var held := PackedVector2Array()
		for bone: String in DOWN:
			var point: Vector3 = at.call(bone)
			if point.y <= DOWN[bone]:
				held.append(Vector2(point.x, point.z))
		var past: float = _past(held, Vector2(middle.x, middle.z))
		if past > MARGIN:
			found.over.append("%.2f m off at %d" % [past, tick])
		var trunk: Vector3 = (at.call("Neck") as Vector3) - (at.call("Hips") as Vector3)
		var thigh: Vector3 = (at.call("Hips") as Vector3) - (at.call("RightLowerLeg") as Vector3)
		if rad_to_deg(trunk.angle_to(Vector3.UP)) > LEANING and tick > 1 \
				and rad_to_deg(trunk.angle_to(thigh)) < BENT:
			found.board.append(tick)
		var left: Vector3 = at.call("LeftFoot")
		if tick > PLANTED and foot != null:
			found.slid = maxf(found.slid, left.distance_to(foot))
		foot = left
	await s._close()
	return found


## How far a point is outside the outline of the points that hold him up: of a
## line for two of them, of the point for one.
static func _past(held: PackedVector2Array, at: Vector2) -> float:
	if held.is_empty():
		return INF
	var round: PackedVector2Array = held if held.size() < 3 else Geometry2D.convex_hull(held)
	if round.size() > 3 and Geometry2D.is_point_in_polygon(at, round):
		return 0.0
	var near: float = at.distance_to(round[0])
	for i: int in round.size() - 1:
		near = minf(near, at.distance_to(
				Geometry2D.get_closest_point_to_segment(at, round[i], round[i + 1])))
	return near
