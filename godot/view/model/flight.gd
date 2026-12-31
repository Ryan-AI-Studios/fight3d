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
const Shapes := preload("res://view/model/flight_shapes.gd")
const Fold := preload("res://view/model/flight_fold.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")

## His middle, and what he turns about, in hip heights.
const PIVOT := Vector3(0.0, 1.0, 0.0)
## How far the middle comes down as he lands. It goes by his height, in the
## rules' units: all but evenly from SINKS, and his shape settles from LOW.
const SINK: float = 0.75
const SINKS: float = 11000.0
## The ticks after the top of a flight in which he settles to land.
const SETTLING: float = 8.0
const LOW: float = 11000.0
## A body lying flat has its hips this far from the rules' middle. The
## touchdown: a small hop, and a slide into that place from this far short of it,
## in model space, over so many ticks on the floor.
const LIE_AT: float = -0.27
const HOP: float = 0.1
const HOP_TICKS: float = 10.0
const SLIDE: float = 0.2
const SLIDE_TICKS: float = 14.0
## Ticks the launch takes to bend him, and one caught ducking, who has farther
## to go.
const TAKE: float = 3.0
const TAKE_LOW: float = 6.0
## Ticks of lying that begin from the landing shape, and those a roll or a rise
## begun within them takes to leave it.
const TOUCHED: int = 12
const LEFT: float = 8.0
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
## What is kept this far above the floor, in metres.
const ABOVE: Dictionary = {"Head": 0.14, "LeftHand": 0.05, "RightHand": 0.05,
		"LeftFoot": 0.08, "RightFoot": 0.08}

## Poses the rig for a launched fighter and says so. On the first ticks of lying
## after a flight it leaves the landing shape for the rest to be eased from, and
## says false. floor_at is the floor's height in the model's space.
static func apply(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, ticks: float,
		floor_at: float, rest: RefCounted, record: Dictionary = {}) -> bool:
	if fighter.is_empty():
		return false
	var flying: bool = fighter.action == Reactions.LAUNCHED
	# Up early, he leaves the landing shape on the way, so that nothing jumps.
	var early: bool = fighter.action in [Reactions.ROLL, Reactions.RISE, Reactions.SPRING] \
			and int(fighter.down_ticks) - int(fighter.action_tick) < TOUCHED \
			and float(fighter.action_tick) < LEFT
	var landed: bool = int(fighter.down_by) == Reactions.LAUNCH and (early
			or fighter.action == Reactions.LIE and int(fighter.action_tick) < TOUCHED)
	if not flying and not landed:
		return false
	joints.aloft = flying
	var rig: Rig = retarget.rig
	var staff: bool = retarget.has_method("grow")
	var since: float = maxf(ticks, 0.0) if flying else 0.0
	var held := Transform3D(rig.turned("RightHand"), rig.at("WeaponR"))
	var weapon: Transform3D = held.affine_inverse() * HeldWeapon.of(retarget)
	var posed: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	var blow: String = record.get("blow", "")
	var folded: bool = flying and Fold.FOLDS.has(blow) and int(fighter.air_hits) == 0
	var low: bool = flying and int(fighter.air_hits) == 0 and int(fighter.get("struck_low", 0)) != 0
	var taken: float = 1.0 if folded or landed or int(fighter.air_hits) > 0 \
			else clampf(since / TAKE, 0.0, 1.0)
	# One caught ducking goes into the flight from there, a fold too, and shows
	# the start of it on the first tick, which the freeze holds.
	if low:
		taken = clampf((since + 1.0) / TAKE_LOW, 0.0, 1.0)
	if folded:
		_opening(rig, rest, fighter, since, staff, blow, weapon, floor_at)
	else:
		Crumple._pose(rig, _key(fighter, flying, since, staff), rig.rest("Hips").y, 0.0,
				weapon, staff, rest, 0.0, 0.0, floor_at)
	# Struck again while still opening, he goes on from the shape that blow found.
	# A third blow cannot come while this lasts: only perch blows reach him so
	# early, and after one the attacker needs 27 ticks or more to land another.
	var was: Dictionary = record.get("was", {})
	if flying and int(fighter.air_hits) == 1 and not was.is_empty() \
			and float(was.action_tick) < Fold.UNFOLD and since < Fold.AGAIN_ARMS.y:
		var bent: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		_opening(rig, rest, was, float(was.action_tick), staff, blow, weapon, floor_at)
		var from: Vector3 = rig.at("Hips")
		Fold.again(rig, rest, rest.read(rig), bent, since)
		rig.place("Hips", from.lerp(at, smoothstep(Fold.AGAIN_TRUNK.x, Fold.AGAIN_TRUNK.y, since)))
	if landed and early:
		taken = 1.0 - (float(fighter.action_tick) + 1.0) / (LEFT + 1.0)
	if taken < 1.0:
		var bent: Array[Quaternion] = rest.read(rig)
		var at: Vector3 = rig.at("Hips")
		rest.blend(rig, posed, bent, taken)
		# Evenly from a duck: eased, the middle ticks would be a jump.
		rig.place("Hips", hips.lerp(at, taken if low else smoothstep(0.0, 1.0, taken)))
	var clear: float = 0.0
	for bone: String in ABOVE:
		clear = maxf(clear, floor_at + float(ABOVE[bone]) - rig.at(bone).y)
	rig.place("Hips", rig.at("Hips") + Vector3.UP * clear)
	# The scabbard is the sash's: it goes with the hips, a little behind.
	if rig.id("Scabbard") >= 0 and flying:
		var late: float = _turn(fighter, flying, since - SCABBARD_LATE) \
				- _turn(fighter, flying, since)
		rig.turn("Scabbard", Basis(Vector3.BACK, deg_to_rad(late)) * rig.turned("Scabbard"))
	# Lying, it is where the pose's own lie is that the rest is laid.
	if not flying:
		rig.place("Hips", Vector3(hips.x, rig.at("Hips").y, hips.z))
	# The weapon goes with the hand, so only once nothing moves the body again.
	var carried := Transform3D(rig.turned("RightHand"), rig.at("WeaponR")) * weapon
	HeldWeapon.carry(retarget, carried)
	var before: Variant = joints.get("tail")
	Crumple._wag(rig, joints, taken, 1.0)
	if before != null:
		# A long curve that the turn leaves behind.
		var behind: float = deg_to_rad(_turn(fighter, flying, since)
				- _turn(fighter, flying, since - TAIL_LATE))
		var shape := Vector3(-0.9 + behind, 0.35 + 0.4 * sin(since * 0.12), 1.7 - behind * 0.6)
		joints.tail = (before as Vector3).lerp(shape, taken)
	return flying


# Poses the rig as he opens out of the fold, this long after the launch.
static func _opening(rig: Rig, rest: RefCounted, fighter: Dictionary, since: float, staff: bool,
		blow: String, weapon: Transform3D, floor_at: float) -> void:
	Crumple._pose(rig, Fold.key(blow, staff), rig.rest("Hips").y, 0.0, weapon,
			staff, rest, 0.0, 0.0, floor_at)
	var folded: Array[Quaternion] = rest.read(rig)
	var hips: Vector3 = rig.at("Hips")
	Crumple._pose(rig, _key(fighter, true, since, staff), rig.rest("Hips").y, 0.0, weapon,
			staff, rest, 0.0, 0.0, floor_at)
	Fold.unfold(rig, rest, folded, rest.read(rig), since)
	rig.place("Hips", hips.lerp(rig.at("Hips"), Fold.gone(since)))


## Lays the touchdown over the posed model: coming down he draws out to where a
## flat body lies, lands short of it, hops and slides in.
static func land(retarget: RefCounted, fighter: Dictionary) -> void:
	if fighter.is_empty() or int(fighter.down_by) != Reactions.LAUNCH:
		return
	var ahead: float = 0.0
	var up: float = 0.0
	if fighter.action == Reactions.LAUNCHED:
		ahead = (LIE_AT + SLIDE) * smoothstep(0.0, 1.0, 1.0 - float(fighter.y) / LOW) \
				* _coming(fighter)
	elif fighter.action in [Reactions.LIE, Reactions.ROLL, Reactions.RISE, Reactions.SPRING]:
		var ticks: float = fighter.down_ticks
		ahead = SLIDE * (1.0 - sin(minf(ticks / SLIDE_TICKS, 1.0) * PI * 0.5))
		up = HOP * sin(minf(ticks / HOP_TICKS, 1.0) * PI)
	var by := Vector3(ahead, up, 0.0)
	if by == Vector3.ZERO:
		return
	var rig: Rig = retarget.rig
	rig.place("Hips", rig.at("Hips") + by)
	if retarget.has_method("grow"):
		retarget.staff.origin += by
	else:
		retarget.grip += by
		retarget.point += by


# The turn in degrees at this many ticks since the last blow. Before it, what
# trails behind goes on at the rate the blow found.
static func _turn(fighter: Dictionary, flying: bool, since: float) -> float:
	if not flying:
		return fighter.down_turn
	if since < 0.0 and int(fighter.air_hits) > 0:
		return float(fighter.down_turn) + since * float(fighter.down_rate)
	var ago: float = maxf(float(fighter.action_tick) - maxf(since, 0.0), 0.0)
	var whole: int = int(ago)
	return lerpf(Tumble.at(fighter, whole), Tumble.at(fighter, whole + 1), ago - float(whole))


static func _twist(fighter: Dictionary, since: float) -> float:
	var ago: float = maxf(float(fighter.action_tick) - since, 0.0)
	var whole: int = int(ago)
	return lerpf(Tumble.twist(fighter, whole), Tumble.twist(fighter, whole + 1), ago - float(whole))


# The shape at this tick, turned over about his middle, as crumple.gd poses one.
static func _key(fighter: Dictionary, flying: bool, since: float,
		staff: bool) -> Dictionary:
	var turns: Array = [_turn(fighter, flying, since), _turn(fighter, flying, since - ARMS_LATE),
			_turn(fighter, flying, since - LEFT_LATE), _turn(fighter, flying, since - RIGHT_LATE)]
	var turn: float = turns[0]
	var hits: int = fighter.air_hits
	var kind: int = Tumble.kind(fighter.reeled_by) if hits > 0 else Shapes.LAUNCH
	# Lying, only the landing shape is left of it.
	var shape: Dictionary = Shapes.of(kind if flying else Shapes.LAUNCH, since, turns, staff, hits)
	var twist: float = 0.0
	if flying and hits > 0:
		var was: int = Tumble.kind(fighter.down_was) if hits > 1 else Shapes.LAUNCH
		var found: float = fighter.down_turn
		var before: Dictionary = Shapes.of(was, fighter.down_since, [found, found, found, found],
				staff, hits - 1)
		var body: float = smoothstep(0.0, Shapes.STRUCK, since)
		var trailing: float = smoothstep(Shapes.HEAD_LATE, Shapes.STRUCK + Shapes.HEAD_LATE, since)
		for name: String in shape:
			var part: float = trailing if name in ["neck", "handL", "handR"] else body
			shape[name] = lerp(before[name], shape[name], part)
	twist = _twist(fighter, since) if flying else 0.0
	# Near the floor, coming down, he settles into the landing shape and sinks.
	var coming: float = _coming(fighter) if flying else 1.0
	var height: float = 0.0 if not flying else float(fighter.y)
	var low: float = smoothstep(0.0, 1.0, 1.0 - height / LOW) * coming
	var down: float = clampf(1.0 - height / SINKS, 0.0, 1.0)
	down = lerpf(down, smoothstep(0.0, 1.0, down), 0.3) * coming
	var landing: Array = Shapes.row(Shapes.TRUNK, turn)
	var tight: float = 1.0 if staff else 0.0
	# Driven down, chin to chest, so that the upper back touches first.
	var tuck: float = 1.0 if kind == Tumble.DOWNWARD else 0.0
	var key: Dictionary = {"roll": 0.0, "airborne": true, "yaw": twist, "toes": 20.0,
			"turn": turn, "neck": lerpf(shape.neck, landing[2] + 30.0 * tuck, low),
			"pitch": lerpf(shape.bend, landing[1] + 25.0 * tuck, low)
					+ 6.0 * tight * smoothstep(40.0, 76.0, turn),
			"hips": Vector3(float(shape.back) * (1.0 - low), 0.98, 0.0)}
	for side: int in 2:
		var short: String = "L" if side == 0 else "R"
		var out: float = -1.0 if side == 0 else 1.0
		var leg: Vector2 = shape["leg" + str(side)]
		var hip: float = lerpf(leg.x, 68.0 if side == 0 else 44.0, low)
		var knee: float = lerpf(leg.y, 62.0 if side == 0 else 40.0, low)
		var joint := Vector3(0.0, 0.96, lerpf(shape.wide, 0.13, low) * out)
		var aside := Vector3(0.0, 0.0, float(shape.aside) * (1.0 - low))
		var bent: Vector3 = joint + _down(hip)
		key["knee" + short] = bent + Vector3(0.1, 0.0, 0.05 * out)
		key["foot" + short] = bent + _down(hip - knee) + aside
		var hand: Vector3 = shape["hand" + short]
		key["hand" + short] = hand.lerp(Vector3(0.05, 0.92, 0.58 * out), low)
	var back := Basis(Vector3.BACK, deg_to_rad(turn))
	var trailing := Basis(Vector3.BACK, deg_to_rad(clampf(turns[1], turn - 35.0, turn + 35.0)))
	var spun := Basis(Vector3.UP, deg_to_rad(twist))
	var sunk: Vector3 = Vector3.DOWN * SINK * down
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
	var way: Vector3 = Basis(Vector3.BACK, shape.sway) * (trailing * spun
			* Vector3(-0.4, -0.62, 0.67).normalized())
	way.y = lerpf(minf(way.y, RAISED), 0.0, low)
	# One that stood straight up or down would have no way left once level.
	var flat := Vector2(way.x, way.z)
	if flat.length() < 0.2:
		flat = (flat.normalized() if flat.length() > 0.001 else Vector2.DOWN) * 0.2
		way = Vector3(flat.x, way.y, flat.y)
	key.staff = way.normalized()
	return key


# How far he is on his way down, 0 to 1. One thrown up, or knocked up again, is
# not landing however low he is: it comes to him over the ticks after the top.
static func _coming(fighter: Dictionary) -> float:
	var gravity: float = maxf(float(fighter.gravity), 1.0)
	var past: float = -float(fighter.rise) / gravity
	# Low over the floor the fall from the top is over sooner: he has all but
	# settled by the floor even so.
	var fall: float = sqrt(float(fighter.rise) ** 2 + 2.0 * gravity * float(fighter.y)) / gravity
	var share: float = smoothstep(0.0, clampf(fall, 1.0, SETTLING), past)
	# A blow that found him coming down: what there was of that goes out of him
	# over as long. One that found him at the top found none.
	if int(fighter.air_hits) > 0:
		var had: float = smoothstep(0.0, SETTLING, float(fighter.down_fell))
		share = maxf(share, had * (1.0 - smoothstep(0.0, SETTLING, float(fighter.action_tick))))
	return share


# A thigh's length at this angle forward of straight down.
static func _down(degrees: float) -> Vector3:
	return Vector3(sin(deg_to_rad(degrees)), -cos(deg_to_rad(degrees)), 0.0) * THIGH
