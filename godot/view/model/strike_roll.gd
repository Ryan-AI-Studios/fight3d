# A strike starts in the hips and rolls up: the hips turn first, the chest after
# them, on the stand-in's joints before the model is posed to them. Nothing after
# this turns the chest to make room. All of it is read off the attack time, so a
# stopped tick is a stopped body.
extends RefCounted

## Only these strikes yet. Headings in degrees, left of the opponent is positive,
## wound up, at the hit and followed through: hips, then chest.
const FIRST: Dictionary = {
	"Straight Cut": [Vector3(-8.0, 8.0, 10.0), Vector3(-8.0, 5.0, 9.0)],
	"First Wind": [Vector3(-28.0, 20.0, 45.0), Vector3(-40.0, 13.0, 65.0)],
	"Lazy Swing": [Vector3(-40.0, 18.0, 42.0), Vector3(-69.0, -12.0, 49.0)],
	"Pole Drop": [Vector3(10.0, -8.0, -18.0), Vector3(4.0, -8.0, -38.0)],
	"Turning Tide": [Vector3(-28.0, 30.0, 38.0), Vector3(-40.0, 25.0, 55.0)],
	"Rising Moon": [Vector3(-20.0, 18.0, 24.0), Vector3(-24.0, 18.0, 24.0)],
	"Root Splitter": [Vector3(-10.0, 8.0, 12.0), Vector3(-10.0, 5.0, 11.0)],
	# The close strikes: an elbow with the left arm turns right, a knee from the
	# right leg turns left.
	"Lee Side": [Vector3(10.0, -28.0, -32.0), Vector3(14.0, -38.0, -44.0)],
	"Short Answer": [Vector3(-12.0, 14.0, 16.0), Vector3(-16.0, 18.0, 22.0)],
	"Threshold": [Vector3(-8.0, 16.0, 18.0), Vector3(-6.0, 8.0, 10.0)],
	"Elbow Room": [Vector3(10.0, -28.0, -32.0), Vector3(14.0, -38.0, -44.0)],
	"Stub": [Vector3(-14.0, 14.0, 18.0), Vector3(-20.0, 20.0, 26.0)],
	"Knock Knock": [Vector3(-8.0, 16.0, 18.0), Vector3(-6.0, 8.0, 10.0)],
}
## When the hips and then the chest set out, peak and end, in ticks from the hit,
## where a strike differs from the others.
const HIPS_AT: Array[float] = [-9.0, 0.0, 4.0]
const CHEST_AT: Array[float] = [-5.0, 0.0, 7.0]
const EARLIER: Dictionary = {"Turning Tide": [-10.0, -7.0], "Lee Side": [-6.0, -3.0],
		"Short Answer": [-6.0, -3.0], "Threshold": [-6.0, -3.0], "Elbow Room": [-6.0, -3.0],
		"Stub": [-6.0, -3.0], "Knock Knock": [-6.0, -3.0]}
## Where the left elbow leads in an elbow strike, forward, up and to his right:
## as it arrives from its own side and as it leaves across; the middle one is how
## the right one hangs.
const LEADS: Array[Vector3] = [Vector3(1.0, 0.3, -0.25), Vector3(-0.3, -0.7, 0.65),
		Vector3(0.8, 0.5, 0.7)]
## What the body does besides turning, as [tick from the hit, value] in order:
## the hips' height and way forward in meters, and how far the trunk arches back
## in radians, folding forward below zero. Legs stay planted, so a lower hip is
## bent knees.
const BODY: Dictionary = {
	# Weight goes on to the front foot.
	"Turning Tide": {"rise": [[-8.0, 0.0], [-2.0, -0.07], [0.0, -0.11], [3.0, -0.09]], "drive": [[-7.0, 0.0], [0.0, 0.11]],
			"arch": [[-6.0, 0.0], [0.0, -0.14]]},
	# Down, then up out of the legs with the blade.
	"Rising Moon": {"rise": [[-19.0, 0.0], [-9.0, -0.15], [-4.0, -0.15], [0.0, -0.075], [4.0, -0.03]],
			"drive": [[-5.0, 0.0], [0.0, 0.14], [4.0, 0.01]],
			"arch": [[-19.0, 0.0], [-9.0, -0.12], [-4.0, -0.12], [0.0, 0.05], [4.0, 0.08]],
			"head": [[-6.0, 0.0], [0.0, 0.2], [8.0, 0.1], [14.0, 0.0]]},
	# The spine as a bow, then folded from the hips with the knees giving.
	"Root Splitter": {"rise": [[-3.0, 0.0], [1.0, -0.035]], "drive": [[-6.0, 0.0], [0.0, 0.06]],
			"arch": [[-20.0, 0.0], [-9.0, 0.2], [-6.0, 0.2], [-4.0, 0.28], [-3.0, 0.24], [0.0, -0.55], [3.0, -0.68], [10.0, -0.72]],
			"bow": [[-3.0, 0.0], [0.0, 0.4]]},
}
## From this far ahead, in meters, a body begins to give way to the reach, and
## by the second it has given it all.
const STRETCHED := Vector2(1.3, 1.6)
## The most a chest is turned ahead of or behind its hips.
const APART: float = 45.0
## The hips are already slowing at the hit: the share of their pace they keep.
const HIPS_SLOW: float = 0.4
## This cut drives forward and drops from the back foot, the trunk folding over
## the hips: meters, meters and radians. The other drop is bent so far already
## that the same would put his face in his hands.
const DRIVEN: Array[String] = ["Straight Cut"]
const DRIVE: float = 0.07
const DROP: float = 0.06
const FOLD: float = 0.14
## A staff strike's elbows, left then right, ride one arc each from the wind-up
## to the hit: the way from the shoulder to the elbow at the wind-up, half way
## and at the hit, forward, up and to his right. Left to the arms' own rules they
## cross over in one tick.
const ELBOWS: Dictionary = {
	"Lazy Swing": [[Vector3(-21, -2, 18), Vector3(0, -4, 26), Vector3(27, 5, 1)],
			[Vector3(-11, -21, 14), Vector3(0, -6, 27), Vector3(23, 6, 15)]],
	"Pole Drop": [[Vector3(-24, 12, 9), Vector3(-6, -22, 16), Vector3(16, -23, 2)],
			[Vector3(-9, 8, 25), Vector3(-16, 0, 23), Vector3(-22, -6, 16)]],
}
## The tick after the hit at which an elbow goes back to the arms' own rules. The
## drop's hands stand still through the blow's hold, so its elbow waits longer.
const ELBOWS_LEAVE: Dictionary = {"Lazy Swing": 1.0, "Pole Drop": 7.0}
## The ticks before the hit that the elbows are on their way.
const ARC: float = 5.0
## The most an elbow turns about its arm in a tick of a staff strike, in radians.
const ELBOW_ROUND: float = PI * 0.17
## A held finish lets go: how far the chest comes back, in degrees.
const LET: float = 6.0
## Held hands are not a still body: before a cut straight down the chest opens,
## these degrees round and radians back.
const OPEN_ROUND: float = 3.0
const OPEN_BACK: float = 0.09
## A drop's tail sinks once it has landed, in radians at its root.
const TAIL_SINK: float = 0.35
## The back heel's lift, in radians, and how much of the hips' turn its foot
## takes on its toes.
const HEEL_UP: float = 0.5
const HEEL_TURN: float = 0.6
## The held hands draw this much further back while the hips already come on.
const DRAW: float = 0.06


## joints turned for the strike named, attack_time ticks into it, or as they were.
static func into(retarget: RefCounted, joints: Dictionary, attack: String, move: Dictionary,
		attack_time: float) -> Dictionary:
	# From this draw alone: a strike broken off leaves nothing behind.
	retarget.arms.struck = 0.0
	if move.is_empty() or not FIRST.has(attack):
		return joints
	var total: float = float(move.total)
	# The tick the blow is stopped on.
	var hit: float = float(move.start) - 1.0
	var wound: float = hit * 0.5
	var home: float = 1.0 - smoothstep(hit + 6.0, total, attack_time)
	# The chest is not turned for room by anything that comes after.
	# At one far off the arms are at full stretch, and a strike with a body of its
	# own has no room left to drop, drive or hold the chest to its order.
	var planted: float = 1.0 - smoothstep(STRETCHED.x, STRETCHED.y, retarget.lunge.stretch) \
			if BODY.has(attack) else 1.0
	retarget.arms.struck = smoothstep(0.0, 3.0, attack_time) \
			* (1.0 - smoothstep(total - 5.0, total, attack_time)) * planted
	var keys: Array = FIRST[attack]
	var out: Dictionary = joints.duplicate()
	var down: bool = move.kind != "horizontal"
	var drive: float = smoothstep(hit - 7.0, hit - 2.0, attack_time) * home if DRIVEN.has(attack) else 0.0
	var low: Transform3D = joints.hips
	var high: Transform3D = joints.trunk
	# The hips are the last to turn away and the first to come back.
	var early: Array = EARLIER.get(attack, [HIPS_AT[0], CHEST_AT[0]])
	out.hips = _headed(low, _turn(keys[0], [hit + early[0], hit + HIPS_AT[1], hit + HIPS_AT[2]],
			attack_time, HIPS_SLOW), smoothstep(1.0, hit + early[0] + 1.0, attack_time) * home)
	var open: float = smoothstep(hit - 10.0, hit - 4.0, attack_time) \
			* (1.0 - smoothstep(hit - 4.0, hit, attack_time)) if DRIVEN.has(attack) else 0.0
	var let_go: float = LET * smoothstep(hit + 5.0, hit + 11.0, attack_time) \
			if keys[1].z > 0.0 else 0.0
	out.trunk = _headed(high, _turn(keys[1], [hit + early[1], hit + CHEST_AT[1], hit + CHEST_AT[2]],
			attack_time, HIPS_SLOW if BODY.has(attack) else 1.0)
			+ OPEN_ROUND * open - let_go,
			smoothstep(0.0, wound, attack_time) * home)
	var apart: float = rad_to_deg(angle_difference(_heading(out.hips), _heading(out.trunk)))
	out.trunk = _headed(out.trunk, rad_to_deg(_heading(out.hips))
			+ clampf(apart, -APART, APART), 1.0)
	out.hips.origin += Vector3(DRIVE, -DROP, 0.0) * drive
	out.trunk.basis = out.trunk.basis * Basis(Vector3.BACK, OPEN_BACK * open - FOLD * drive)
	if BODY.has(attack):
		var body: Dictionary = BODY[attack]
		var since: float = attack_time - hit
		out.hips.origin += Vector3(_along(body.drive, since), _along(body.rise, since), 0.0) * home * planted
		var arch: float = _along(body.arch, since) * home
		out.trunk.basis = out.trunk.basis * Basis(Vector3.BACK, arch)
		# The share of a fold that the hips take, so the spine does not do it all.
		if body.has("bow"):
			out.hips.basis = out.hips.basis * Basis(Vector3.BACK, arch * _along(body.bow, since) * planted)
		if body.has("head"):
			out.head.basis = out.head.basis * Basis(Vector3.BACK, _along(body.head, since) * home * planted)
	if ELBOWS.has(attack):
		var part: float = smoothstep(hit - ARC, hit, attack_time)
		var ways: Array[Vector3] = []
		for arm: Array in ELBOWS[attack]:
			var from: Vector3 = (arm[0 if part < 0.5 else 1] as Vector3).normalized()
			var to: Vector3 = (arm[1 if part < 0.5 else 2] as Vector3).normalized()
			ways.append(from.slerp(to, part * 2.0 - floorf(minf(part * 2.0, 1.0))))
		out.elbow_ways = ways
		out.elbow_round = ELBOW_ROUND
		out.elbow_much = smoothstep(hit - 10.0, hit - 7.0, attack_time) \
				* (1.0 - smoothstep(hit + ELBOWS_LEAVE[attack], hit + ELBOWS_LEAVE[attack] + 5.0,
				attack_time))
	if move.get("close", "") == "elbow":
		# The elbow comes from its own side and travels across, so that a jaw can
		# be turned by it. The staff fighter's head sits low: his comes in under
		# his mouth.
		# The sword fighter's elbow has less far to go: it sets off across later.
		var late: float = 1.5 if attack == "Lee Side" else 0.0
		var across: Vector3 = LEADS[0].lerp(LEADS[2],
				smoothstep(hit - 1.0 + late, hit + 2.0 + late, attack_time))
		# A tall one's shoulder is what the raised free hand is after: up with it.
		var raised: float = clampf((float(joints.off_hand.y) - 1.0) / 0.3, 0.0, 1.0)
		var up: float = lerpf(0.5, 1.5, raised) if attack == "Elbow Room" else 1.0
		var lead: Vector3 = across * Vector3(1.0, up, 1.0)
		out.elbow_ways = [lead.normalized(), LEADS[1].normalized()]
		out.elbow_free = true
		out.elbow_much = smoothstep(hit - 6.0, hit - 1.0, attack_time) \
				* (1.0 - smoothstep(hit + 4.0, hit + 10.0, attack_time))
	if down and out.has("tail"):
		out.tail += Vector3.LEFT * TAIL_SINK * smoothstep(hit + 7.0, hit + 18.0, attack_time) * home
	var ankles: Array = joints.ankles
	var rear: float = 0.0 if (ankles[0] as Vector3).x < (ankles[1] as Vector3).x else 1.0
	var lift: float = smoothstep(hit - 6.0, hit, attack_time) * home
	# The foot turns only as far as its heel is up, or it would snap flat.
	var turn: float = 0.0 if down else HEEL_TURN * maxf(_heading(out.hips), 0.0) * lift
	out.heel = Vector3(rear, HEEL_UP * lift, turn)
	var draw := Vector3.LEFT * DRAW * smoothstep(hit - 9.0, hit - 3.0, attack_time) \
			* (1.0 - smoothstep(hit - 3.0, hit, attack_time))
	for name: String in ["sword", "staff"]:
		if out.has(name):
			var held: Transform3D = out[name]
			held.origin += draw
			out[name] = held
	if out.has("off_hand"):
		out.off_hand += draw
	return out


# Eased from each [tick, value] to the next, and held at the ends.
static func _along(keys: Array, time: float) -> float:
	var value: float = keys[0][1]
	for i: int in range(1, keys.size()):
		value = lerpf(value, keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], time))
	return value


# joint turned about the upright toward the heading, by this much of the way.
static func _headed(joint: Transform3D, heading: float, much: float) -> Transform3D:
	var by: float = angle_difference(_heading(joint), deg_to_rad(heading)) * much
	return Transform3D(Basis(Vector3.UP, by) * joint.basis, joint.origin)


static func _heading(joint: Transform3D) -> float:
	var ahead: Vector3 = joint.basis * Vector3.RIGHT
	return atan2(-ahead.z, ahead.x)


# A curve through the three headings at these times that never overshoots one and
# never stops between two that go the same way.
static func _turn(keys: Vector3, at: Array, time: float, pace: float) -> float:
	if time <= at[0]:
		return keys.x
	if time >= at[2]:
		return keys.z
	var first: float = (keys.y - keys.x) / (at[1] - at[0])
	var then: float = (keys.z - keys.y) / (at[2] - at[1])
	var middle: float = 2.0 * first * then / (first + then) if first * then > 0.0 else 0.0
	middle *= pace
	var i: int = 0 if time < at[1] else 1
	var span: float = at[i + 1] - at[i]
	var part: float = (time - at[i]) / span
	var square: float = part * part
	var cube: float = square * part
	var from: float = keys[i]
	var to: float = keys[i + 1]
	var out_of: float = 0.0 if i == 0 else middle
	var into_it: float = middle if i == 0 else 0.0
	return (2.0 * cube - 3.0 * square + 1.0) * from + (cube - 2.0 * square + part) * span * out_of \
			+ (-2.0 * cube + 3.0 * square) * to + (cube - square) * span * into_it
