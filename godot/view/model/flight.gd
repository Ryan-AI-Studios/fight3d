# A launched fighter turns over backward as he flies. The rules fly his middle;
# everything here turns about it. How far over he is comes from sim/tumble.gd.
# The shape he makes goes by the time since the last blow: from the launch bowed,
# curling at the top and opening; after a blow in the air, its own moves, begun
# from the shape that blow found him in. All of it is read from the state.
extends RefCounted

const Rig := preload("res://view/model/rig.gd")
const Crumple := preload("res://view/model/crumple.gd")
const Reactions := preload("res://sim/reactions.gd")
const Tumble := preload("res://sim/tumble.gd")

## His middle, and what he turns about, in hip heights.
const PIVOT := Vector3(0.0, 1.0, 0.0)
## How far the middle comes down as he lands, from this low, in the rules' units.
const SINK: float = 0.75
const LOW: float = 7000.0
## Ticks the launch takes to bend him, and a blow in the air to change him.
const TAKE: float = 3.0
const STRUCK: float = 5.0
## Ticks the head and hands come after the body.
const HEAD_LATE: float = 2.0
## Ticks of lying that begin from the landing shape.
const TOUCHED: int = 12
## Ticks each part is behind the hips as he turns.
const LEFT_LATE: float = 4.0
const RIGHT_LATE: float = 7.0
const ARMS_LATE: float = 5.0
const SCABBARD_LATE: float = 3.0
const TAIL_LATE: float = 9.0
const THIGH: float = 0.47
## His head above his middle, how far a hand may rise over it, and the most the
## weapon may point upward.
const HEAD: float = 0.75
const OVER: float = 0.1
const RAISED: float = 0.3
## How far a level blow twists him about his own length.
const TWIST: float = 70.0
## The kind of a segment that began with the launch and not with a blow.
const LAUNCH: int = -1
## What is kept this far above the floor, in metres.
const ABOVE: Dictionary = {"Head": 0.14, "LeftHand": 0.05, "RightHand": 0.05,
		"LeftFoot": 0.08, "RightFoot": 0.08}

## By degrees turned: [turn, bend forward, neck, left hand, right hand]. The
## hands are upright, x ahead and z to his right.
const TRUNK: Array = [
		[8.0, -30.0, -22.0, Vector3(0.14, 0.82, -0.42), Vector3(0.1, 0.82, 0.42)],
		[36.0, -10.0, -10.0, Vector3(0.45, 1.15, -0.48), Vector3(0.4, 1.0, 0.5)],
		[76.0, 40.0, 16.0, Vector3(0.3, 1.12, -0.68), Vector3(0.22, 0.95, 0.66)],
		[102.0, 36.0, 16.0, Vector3(0.22, 1.2, -0.7), Vector3(0.18, 0.95, 0.66)],
		[116.0, 8.0, 24.0, Vector3(0.05, 1.15, -0.7), Vector3(0.2, 1.0, 0.6)],
		[150.0, -4.0, 30.0, Vector3(0.3, 1.0, -0.62), Vector3(0.3, 0.9, 0.6)]]
## By degrees turned: [turn, hip, knee]. Knees to the chest at the top; the
## trunk's own bend adds to the hip.
const LEGS: Array = [[8.0, 6.0, 16.0], [36.0, 34.0, 52.0], [66.0, 84.0, 116.0],
		[100.0, 86.0, 118.0], [118.0, 62.0, 80.0], [150.0, 32.0, 50.0]]
## A level blow, by ticks since it landed: [tick, bend, neck, hips back, leading
## hip and knee, other hip and knee, left hand, right hand]. He snaps shut round
## it, is flung open past any rest, and goes loose.
const SNAP: Array = [6.0, 72.0, 22.0, -0.1, 100.0, 118.0, 78.0, 100.0,
		Vector3(0.55, 1.2, -0.34), Vector3(0.52, 1.1, 0.36)]
const FLUNG: Array = [12.0, -30.0, -18.0, 0.06, 66.0, 78.0, -14.0, 8.0,
		Vector3(-0.05, 1.36, -0.86), Vector3(-0.08, 1.2, 0.88)]
const LOOSE: Array = [32.0, 8.0, 12.0, -0.02, 56.0, 66.0, 18.0, 28.0,
		Vector3(0.15, 1.0, -0.7), Vector3(0.1, 0.9, 0.68)]


## Poses the rig for a launched fighter and says so. On the first ticks of lying
## after a flight it leaves the landing shape for the rest to be eased from, and
## says false. floor_at is the floor's height in the model's space.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, ticks: float,
		floor_at: float, rest: RefCounted) -> bool:
	if fighter.is_empty():
		return false
	var flying: bool = fighter.action == Reactions.LAUNCHED
	var landed: bool = fighter.action == Reactions.LIE and int(fighter.action_tick) < TOUCHED \
			and int(fighter.down_by) == Reactions.LAUNCH
	if not flying and not landed:
		return false
	joints.aloft = flying
	var rig: Rig = retarget.rig
	var staff: bool = retarget.has_method("grow")
	var since: float = maxf(ticks, 0.0) if flying else 0.0
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * rest.weapon_of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	var key: Dictionary = _key(fighter, flying, since, staff)
	var carried: Transform3D = Crumple._pose(rig, key, rig.rest("Hips").y, 0.0, weapon,
			staff, rest, 0.0, 0.0, floor_at)
	var taken: float = 1.0 if landed or int(fighter.air_hits) > 0 \
			else clampf(since / TAKE, 0.0, 1.0)
	if taken < 1.0:
		var bent: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, posed, bent, taken)
		rig.place("Hips", hips.lerp(at, smoothstep(0.0, 1.0, taken)))
	var clear: float = 0.0
	for bone: String in ABOVE:
		clear = maxf(clear, floor_at + float(ABOVE[bone]) - rig.at(bone).y)
	rig.place("Hips", rig.at("Hips") + Vector3.UP * clear)
	# The scabbard is the sash's: it goes with the hips, a little behind.
	if rig.id("Scabbard") >= 0 and flying:
		var late: float = _turn(fighter, flying, since - SCABBARD_LATE) \
				- _turn(fighter, flying, since)
		rig.turn("Scabbard", Basis(Vector3.BACK, deg_to_rad(late)) * rig.turned("Scabbard"))
	carried = Transform3D(rig.turned("RightHand"), rig.at("WeaponR")) * weapon
	rest.carry(retarget, carried)
	var before: Variant = joints.get("tail")
	Crumple._wag(rig, joints, taken, 1.0)
	if before != null:
		# A long curve that the turn leaves behind.
		var behind: float = deg_to_rad(_turn(fighter, flying, since)
				- _turn(fighter, flying, since - TAIL_LATE))
		var shape := Vector3(-0.9 + behind, 0.35 + 0.4 * sin(since * 0.12), 1.7 - behind * 0.6)
		joints.tail = (before as Vector3).lerp(shape, taken)
	return flying


# The turn in degrees at this many ticks since the last blow.
static func _turn(fighter: Dictionary, flying: bool, since: float) -> float:
	if not flying:
		return Tumble.DROPPED if Tumble.kind(fighter.reeled_by) == Tumble.DOWNWARD \
				and int(fighter.air_hits) > 0 else Tumble.LANDS
	var ago: float = maxf(float(fighter.action_tick) - maxf(since, 0.0), 0.0)
	var whole: int = int(ago)
	return lerpf(Tumble.at(fighter, whole), Tumble.at(fighter, whole + 1), ago - float(whole))


# The row of a table at this point, each value between its neighbours'.
static func _row(table: Array, at: float) -> Array:
	var next: int = 1
	while next < table.size() - 1 and float(table[next][0]) < at:
		next += 1
	var from: Array = table[next - 1]
	var to: Array = table[next]
	var part: float = clampf((at - float(from[0])) / (float(to[0]) - float(from[0])), 0.0, 1.0)
	var row: Array = []
	for i: int in from.size():
		row.append(lerp(from[i], to[i], part))
	return row


# The shape of one stretch of the flight, so many ticks into it. turns are the
# turn of the hips, of the hands behind them, and of the left and right leg.
# hits is how many blows in the air had landed when it began.
static func _shape(kind: int, ticks: float, turns: Array, staff: bool, hits: int) -> Dictionary:
	var turn: float = turns[0]
	var tight: float = 1.0 if staff else 0.0
	var trunk: Array = _row(TRUNK, turn)
	var hands: Array = _row(TRUNK, turns[1])
	var out: Dictionary = {"bend": trunk[1], "neck": trunk[2], "back": 0.0,
			"handL": hands[3], "handR": hands[4]}
	var deep: float = smoothstep(36.0, 70.0, turn)
	var fold: float = 0.0
	if kind == Tumble.DOWNWARD or kind == Tumble.RISING:
		fold = smoothstep(0.0, STRUCK, ticks) * (1.0 - smoothstep(8.0, 20.0, ticks))
		out.bend = lerpf(out.bend, -8.0 if kind == Tumble.DOWNWARD else 72.0, fold)
		out.neck = lerpf(out.neck, 30.0, fold if kind == Tumble.DOWNWARD else 0.0)
		out.back = -0.08 * fold
	for side: int in 2:
		# One leg leads the other all the way.
		var lead: float = 13.0 if side == 0 else -13.0
		var legs: Array = _row(LEGS, turns[2 + side])
		var hip: float = float(legs[1]) + lead + (10.0 * tight + 14.0 * fold) * deep
		var knee: float = float(legs[2]) + lead + (10.0 * tight + 10.0 * fold) * deep
		# From the launch, and after a rising blow, they open one after the other.
		if kind == LAUNCH or kind == Tumble.RISING:
			var from: float = (28.0 if side == 0 else 38.0) - (8.0 if kind == Tumble.RISING else 0.0)
			var open: float = smoothstep(from, from + 20.0, ticks) * deep
			hip = lerpf(hip, 40.0 + lead, open)
			knee = lerpf(knee, 52.0 + lead, open)
		out["leg" + str(side)] = Vector2(hip, knee)
	if kind == Tumble.LEVEL:
		var table: Array = [SNAP, FLUNG, [18.0] + FLUNG.slice(1), LOOSE]
		var body: Array = _row(table, ticks)
		var late: Array = _row(table, ticks - HEAD_LATE)
		out.bend = body[1] + 6.0 * tight
		out.neck = late[2]
		out.back = body[3]
		out.leg0 = Vector2(body[4], body[5])
		out.leg1 = Vector2(body[6], body[7])
		out.handL = late[8]
		out.handR = late[9]
	# The other leg leads after every other blow.
	if hits > 0 and hits % 2 == 0:
		var first: Vector2 = out.leg0
		out.leg0 = out.leg1
		out.leg1 = first
	return out


# A level blow twists him away, fast out and slowly back.
static func _twist(kind: int, ticks: float, hits: int) -> float:
	if kind != Tumble.LEVEL:
		return 0.0
	return TWIST * (1.0 - 0.7 * smoothstep(14.0, 44.0, ticks)) * (1.0 if hits % 2 == 1 else -1.0)


# The shape at this tick, turned over about his middle, as crumple.gd poses one.
static func _key(fighter: Dictionary, flying: bool, since: float, staff: bool) -> Dictionary:
	var turns: Array = [_turn(fighter, flying, since), _turn(fighter, flying, since - ARMS_LATE),
			_turn(fighter, flying, since - LEFT_LATE), _turn(fighter, flying, since - RIGHT_LATE)]
	var turn: float = turns[0]
	var hits: int = fighter.air_hits
	var kind: int = Tumble.kind(fighter.reeled_by) if hits > 0 else LAUNCH
	# Lying, only the landing shape is left of it.
	var shape: Dictionary = _shape(kind if flying else LAUNCH, since, turns, staff, hits)
	var twist: float = 0.0
	if flying and hits > 0:
		var was: int = Tumble.kind(fighter.down_was) if hits > 1 else LAUNCH
		var found: float = fighter.down_turn
		var before: Dictionary = _shape(was, fighter.down_since, [found, found, found, found],
				staff, hits - 1)
		var body: float = smoothstep(0.0, STRUCK, since)
		var trailing: float = smoothstep(HEAD_LATE, STRUCK + HEAD_LATE, since)
		for name: String in shape:
			var part: float = trailing if name in ["neck", "handL", "handR"] else body
			shape[name] = lerp(before[name], shape[name], part)
		twist = lerpf(_twist(was, fighter.down_since, hits - 1), _twist(kind, since, hits),
				smoothstep(0.0, 10.0, since))
	# Near the floor, coming down, the middle sinks to it.
	var rising: bool = hits == 0 and int(fighter.rise) > 0
	var low: float = 1.0 if not flying else 0.0 if rising \
			else smoothstep(0.0, 1.0, 1.0 - float(fighter.y) / LOW)
	var landing: Array = _row(TRUNK, turn)
	var tight: float = 1.0 if staff else 0.0
	twist *= 1.0 - low
	var key: Dictionary = {"roll": 0.0, "airborne": true, "yaw": twist, "toes": 20.0,
			"turn": turn, "neck": lerpf(shape.neck, landing[2], low),
			"pitch": lerpf(shape.bend, landing[1], low)
					+ 6.0 * tight * smoothstep(40.0, 76.0, turn),
			"hips": Vector3(float(shape.back) * (1.0 - low), 0.98, 0.0)}
	for side: int in 2:
		var short: String = "L" if side == 0 else "R"
		var out: float = -1.0 if side == 0 else 1.0
		var leg: Vector2 = shape["leg" + str(side)]
		var hip: float = lerpf(leg.x, 68.0 if side == 0 else 44.0, low)
		var knee: float = lerpf(leg.y, 62.0 if side == 0 else 40.0, low)
		var joint := Vector3(0.0, 0.96, 0.13 * out)
		var bent: Vector3 = joint + _down(hip)
		key["knee" + short] = bent + Vector3(0.1, 0.0, 0.05 * out)
		key["foot" + short] = bent + _down(hip - knee)
		var hand: Vector3 = shape["hand" + short]
		key["hand" + short] = hand.lerp(Vector3(0.05, 0.92, 0.58 * out), low)
	var back := Basis(Vector3.BACK, deg_to_rad(turn))
	var trailing := Basis(Vector3.BACK, deg_to_rad(clampf(turns[1], turn - 35.0, turn + 35.0)))
	var spun := Basis(Vector3.UP, deg_to_rad(twist))
	var sunk: Vector3 = Vector3.DOWN * SINK * low
	for name: String in ["hips", "footL", "footR", "kneeL", "kneeR", "handL", "handR"]:
		var over: Basis = trailing if name.begins_with("hand") else back
		key[name] = over * (spun * ((key[name] as Vector3) - PIVOT)) + PIVOT + sunk
	# Twisted, an arm held wide would stand straight up: none goes far over the head.
	var head: float = (back * Vector3(0.0, HEAD, 0.0)).y + PIVOT.y + sunk.y
	for name: String in ["handL", "handR"]:
		var hand: Vector3 = key[name]
		key[name] = Vector3(hand.x, minf(hand.y, maxf(head, PIVOT.y + sunk.y) + OVER), hand.z)
	# Out from his back and toward his feet: clear of the body, never upright.
	# As the floor comes up it levels, or its end would go in.
	var way: Vector3 = trailing * spun * Vector3(-0.4, -0.62, 0.67).normalized()
	way.y = lerpf(minf(way.y, RAISED), 0.0, low)
	key.staff = way.normalized()
	return key


# A thigh's length at this angle forward of straight down.
static func _down(degrees: float) -> Vector3:
	return Vector3(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)), 0.0) * THIGH
