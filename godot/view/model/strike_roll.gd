# A strike starts in the hips and rolls up: the hips turn first, the chest after
# them, on the stand-in's joints before the model is posed to them. Nothing after
# this turns the chest to make room. All of it is read off the attack time, so a
# stopped tick is a stopped body.
extends RefCounted

## The strikes and what each one does: view/model/strike_table.gd.
const Table := preload("res://view/model/strike_table.gd")
const FIRST: Dictionary = Table.FIRST
## When the hips and then the chest set out, peak and end, in ticks from the hit,
## where a strike differs from the others.
const HIPS_AT: Array[float] = [-9.0, 0.0, 4.0]
const CHEST_AT: Array[float] = [-5.0, 0.0, 7.0]
const EARLIER: Dictionary = Table.EARLIER
const BODY: Dictionary = Table.BODY
const STAFF: Dictionary = Table.STAFF
## Where the left elbow leads in an elbow strike, forward, up and to his right:
## as it arrives from its own side and as it leaves across; the middle one is how
## the right one hangs.
const LEADS: Array[Vector3] = [Vector3(1.0, 0.3, -0.25), Vector3(-0.3, -0.7, 0.65),
		Vector3(0.8, 0.5, 0.7)]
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
const ELBOWS: Dictionary = Table.ELBOWS
const ELBOWS_LEAVE: Dictionary = Table.ELBOWS_LEAVE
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
## How far a waiting thrust's hand is ahead of the blade's own way.
const LED: float = 0.08
## The held hands draw this much further back while the hips already come on.
const DRAW: float = 0.06


## All here that moves the hands or the shoulders of the strike named, for the
## keys of the arm plans: rows worked out on another body are put aside. "" for a
## strike nothing here touches.
static func said(name: String) -> String:
	if not FIRST.has(name):
		return ""
	var made: Array = [FIRST[name], BODY.get(name), EARLIER.get(name), ELBOWS.get(name),
			ELBOWS_LEAVE.get(name), HIPS_AT, CHEST_AT, HIPS_SLOW, APART, STRETCHED, DRIVEN.has(name),
			DRIVE, DROP, FOLD, OPEN_ROUND, OPEN_BACK, LET, ARC, ELBOW_ROUND, DRAW]
	if BODY.get(name, {}).has("arm_waits"):
		made.append(LED)
	if STAFF.has(name):
		made.append(STAFF[name])
	return str(made)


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
	# Out of a somersault or a crouch a strike waits for the body to be clear of it.
	var after: Array = BODY.get(attack, {}).get("after", [])
	var begun: float = 1.0 if after.is_empty() else smoothstep(after[0], after[1], attack_time - hit)
	if begun <= 0.0:
		return joints
	home *= begun
	# The chest is not turned for room by anything that comes after.
	# At one far off the arms are at full stretch, and a strike with a body of its
	# own has no room left to drop, drive or hold the chest to its order.
	var planted: float = 1.0 - smoothstep(STRETCHED.x, STRETCHED.y, retarget.lunge.stretch) \
			if BODY.has(attack) else 1.0
	retarget.arms.struck = smoothstep(0.0, 3.0, attack_time) \
			* (1.0 - smoothstep(total - 5.0, total, attack_time)) \
			* (1.0 if BODY.get(attack, {}).has("two_hands") else planted) * begun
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
			+ clampf(apart, -APART, APART), begun)
	out.hips.origin += Vector3(DRIVE, -DROP, 0.0) * drive
	out.trunk.basis = out.trunk.basis * Basis(Vector3.BACK, OPEN_BACK * open - FOLD * drive)
	if BODY.has(attack):
		var body: Dictionary = BODY[attack]
		var since: float = attack_time - hit
		out.hips.origin += Vector3(_along(body.drive, since), _along(body.rise, since), 0.0) * home * planted
		# Not faded with the rest: at one far off a fold helps the arms reach.
		var arch: float = _along(body.arch, since) * home
		out.trunk.basis = out.trunk.basis * Basis(Vector3.BACK, arch)
		# The share of a fold that the hips take, so the spine does not do it all.
		if body.has("bow"):
			out.hips.basis = out.hips.basis * Basis(Vector3.BACK, arch * _along(body.bow, since) * planted)
		# A fold of the hips' own, where the trunk is bent far already.
		if body.has("tip"):
			out.hips.basis = out.hips.basis * Basis(Vector3.BACK, _along(body.tip, since) * home * planted)
		if body.has("kneels"):
			out.kneels = true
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
	# In the air there is no floor to raise a heel from.
	if String(move.get("input", "")).begins_with("air") or BODY.get(attack, {}).has("aloft"):
		lift = 0.0
	# The foot turns only as far as its heel is up, or it would snap flat.
	var turn: float = 0.0 if down else HEEL_TURN * maxf(_heading(out.hips), 0.0) * lift
	# A kneeling foot is on its toes already: lifting that heel brings the ankle in,
	# and the knee goes through the floor.
	if not BODY.get(attack, {}).has("kneels"):
		out.heel = Vector3(rear, HEEL_UP * lift, turn)
	# On the ball of the back foot: its toes stay down where the stand-in hops, and
	# the leg reaches for the raised ankle itself, so the hips can make it straight.
	if BODY.get(attack, {}).has("on_ball"):
		out.on_ball = true
		var feet: Array = ankles.duplicate()
		var stood: Vector3 = feet[int(rear)]
		stood.y = lerpf(stood.y, minf(stood.y, float(BODY[attack].on_ball)), lift)
		feet[int(rear)] = stood
		out.ankles = feet
	var draw := Vector3.LEFT * DRAW * smoothstep(hit - 9.0, hit - 3.0, attack_time) \
			* (1.0 - smoothstep(hit - 3.0, hit, attack_time))
	# The staff's line, moved off his head or throat.
	var line: Array = BODY.get(attack, {}).get("staff", STAFF.get(attack, []))
	if not line.is_empty():
		draw += _beside(line, attack_time - hit) * home
	# A thrust's hand arrives with the hit: it is not sent out along the blade ahead.
	if BODY.get(attack, {}).has("arm_waits") and attack_time < hit:
		out.tip = minf(out.tip, retarget.LENGTH)
		# It leads a little while the chest comes round, or the elbow is left behind.
		var led: Transform3D = out.sword
		led.origin.x += LED * smoothstep(hit - 6.0, hit - 4.0, attack_time) \
				* (1.0 - smoothstep(hit - 3.0, hit - 1.0, attack_time))
		out.sword = led
	for name: String in ["sword", "staff"]:
		if out.has(name):
			var held: Transform3D = out[name]
			held.origin += draw
			out[name] = held
	if out.has("off_hand"):
		out.off_hand += draw
	return out


# _along for a way in meters.
static func _beside(keys: Array, time: float) -> Vector3:
	var value: Vector3 = keys[0][1]
	for i: int in range(1, keys.size()):
		value = value.lerp(keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], time))
	return value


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
