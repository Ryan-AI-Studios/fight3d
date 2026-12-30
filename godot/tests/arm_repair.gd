# Draws a strike's planned rows and takes back toward today's arm whatever brings
# it into the trunk or takes its elbow out of range where today's is not. Not a suite.
extends RefCounted

const ArmPlan := preload("res://view/monkey/arm_plan.gd")
const ArmSmooth := preload("res://tests/arm_smooth.gd")
const ElbowRange := preload("res://view/model/elbow_range.gd")

## Meters from the spine's line under which an arm is in the trunk, and an elbow
## may be out of its range; either counts when it is worse than today's by MORE.
const IN_TRUNK: float = 0.11
const OUT: float = 0.073
const MORE: float = 0.03
const MOST_PASSES: int = 6


## rows as make_arm_turns writes them, today its rows of the move as played without
## a plan, chests the chest's turn at each tick and held the row the hit-stop shows.
static func run(view: Node, draws: Array, name: String, move: Dictionary, rows: Array,
		today: Array, chests: Array, held: int) -> Array:
	var plan: RefCounted = view.model(0).retarget.arm_plan
	var height: float = view.model(0).retarget._height
	plan.finding = true
	var was: Array = _measure(view, draws)
	if not ArmPlan.TURNS.has(name) or ArmPlan.TURNS.is_read_only():
		ArmPlan.TURNS = ArmPlan.TURNS.duplicate()
	var said: PackedStringArray = []
	for pass_of: int in MOST_PASSES:
		ArmPlan.TURNS[name] = [ArmPlan.key(name, move, height), rows, [move.start, move.live, move.total]]
		plan.finding = false
		var now: Array = _measure(view, draws)
		plan.finding = true
		said.clear()
		for i: int in mini(now.size(), was.size()):
			for arm: int in 2:
				var near: bool = now[i][arm] < IN_TRUNK and now[i][arm] < was[i][arm] - MORE
				var far: bool = now[i][2 + arm] > OUT and now[i][2 + arm] > was[i][2 + arm] + MORE
				if i == held or not (near or far):
					continue
				said.append("%s tick %d arm %d" % [name, int(rows[i * ArmPlan.WIDE]), arm])
				for j: int in range(maxi(i - 1, 0), mini(i + 2, today.size())):
					if j != held:
						_toward(rows, j, arm, today[j], chests[j], 0.5)
		if said.is_empty():
			return rows
		ArmSmooth.run(rows, chests, held)
	print("left as it is: %s" % ", ".join(said))
	return rows


# One arm of a row, this far toward today's.
static func _toward(rows: Array, row: int, arm: int, today: Array, _chest: Quaternion,
		by: float) -> void:
	var from: int = row * ArmPlan.WIDE + 1 + arm * 8
	var turn := Quaternion(rows[from], rows[from + 1], rows[from + 2], rows[from + 3]).normalized()
	var other := Quaternion(today[arm * 8], today[arm * 8 + 1], today[arm * 8 + 2],
			today[arm * 8 + 3]).normalized()
	turn = turn.slerp(other, by)
	var way := Vector3(rows[from + 4], rows[from + 5], rows[from + 6]).normalized()
	way = ArmSmooth._round(way, Vector3(today[arm * 8 + 4], today[arm * 8 + 5],
			today[arm * 8 + 6]).normalized(), by)
	for k: int in 4:
		rows[from + k] = [turn.x, turn.y, turn.z, turn.w][k]
	for k: int in 3:
		rows[from + 4 + k] = way[k]
	rows[from + 7] = lerpf(rows[from + 7], today[arm * 8 + 7], by)


# Per tick, each arm's least distance from the spine and how far its elbow is out.
static func _measure(view: Node, draws: Array) -> Array:
	var model: Node3D = view.model(0)
	var found: Array = []
	model.reset()
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		if not draw[3]:
			continue
		var rig: RefCounted = model.retarget.rig
		var near: Array = []
		var out: Array = []
		for side: String in ["Left", "Right"]:
			var elbow: Vector3 = rig.at(side + "LowerArm")
			var hand: Vector3 = rig.at(side + "Hand")
			var least: float = INF
			for point: Vector3 in [elbow, elbow.lerp(hand, 0.33), elbow.lerp(hand, 0.66), hand,
					(rig.at("Weapon" + side.left(1)) as Vector3)]:
				least = minf(least, point.distance_to(Geometry3D.get_closest_point_to_segment(point,
						rig.at("Spine"), rig.at("Neck"))))
			near.append(least)
			var over: Vector3 = ElbowRange.outside(rig.at(side + "UpperArm"), elbow, hand,
					rig.turned("UpperChest"), -1.0 if side == "Left" else 1.0)
			out.append(maxf(over.x, maxf(over.y, over.z)))
		found.append([near[0], near[1], out[0], out[1]])
	return found
