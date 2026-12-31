# Where the hands, blade and legs are during a move, worked out from the move's
# data so that no hand-made clips are needed. Body space: feet at the origin,
# front +x, the fighter's right +z. A pose is a Dictionary of:
# hand, blade (direction), length, hip, lean, legs (hip and knee bend each),
# yaw (turn of the trunk).
extends RefCounted

const Units := preload("res://view/units.gd")
const KickPose := preload("res://view/kick_pose.gd")
const Thrust := preload("res://view/thrust_pose.gd")
const Mix := preload("res://view/pose_mix.gd")
const Cast := preload("res://view/cast_pose.gd")

## How high each attack height is aimed, as a fraction of standing height.
const AIM: Dictionary = {"high": 0.84, "mid": 0.58, "low": 0.2}
const BLADE: float = 1.0 # At rest, in meters.
const HANDS_OUT: float = 0.45 # In front of the body when a cut lands, in meters.
## A cut coming down lands with long arms: the hands further out, and no higher than
## this share of height above the hips (more for a high blow), under the shoulders.
const LONGER: float = 0.1
const UNDER: float = 0.19
const UNDER_HIGH: float = 0.24
const CLEAR: float = 0.14 # How much further out a cut up or down swings its hands midway.
## Where a horizontal is drawn back to, level, turned from the front to the right.
const DRAWN: Vector3 = Vector3(-0.9, 0.0, 0.44)
## How high the chest a pose is aimed by is, as a fraction of standing height,
## and how far this side of its middle a blow meets a body.
const CHEST: float = 0.7
const SURFACE: float = 0.22
const JUMPED: float = 0.2 # Feet this far up have jumped a low (combat.json's low_clear_height).
const LAST_TURN: float = 1.2 # The most a swing's last tick turns the blade, in radians.
const THROUGH: float = 4.0 # Ticks after the live ones to carry the blade through.


## The ready stance.
static func guard(height: float) -> Dictionary:
	return {"hand": Vector3(0.38, height * 0.58, 0.04), "blade": Vector3(0.8, 0.6, 0.0),
			"length": BLADE, "hip": height * 0.45, "lean": 0.08, "yaw": 0.0,
			"legs": [Vector2(0.25, -0.35), Vector2(-0.1, -0.25)]}


## time is the attack tick minus one, plus the fraction toward the next tick.
static func at(move: Dictionary, time: float, height: float, base: Dictionary = {},
		chest: Vector3 = Vector3.INF) -> Dictionary:
	if move.kind == "kick":
		return KickPose.at(move, time, height, guard(height), base, chest)
	if move.has("cast"):
		return Cast.at(move, time, height, guard(height))
	return _cut(move, time, height, chest)


## Where an attack is drawn to land, in the attacker's space: at the height the
## move names on the opponent, or straight ahead if there is none to aim by. It
## never follows one the move cannot touch: not out of its reach or its lane,
## and a low not up after one who has jumped it.
static func contact(move: Dictionary, height: float, chest: Vector3) -> Vector3:
	var reach: float = float(move.reach) / Units.METER + preload("res://view/reach_in.gd").cut(move, chest)
	var aim: float = height * float(AIM[move.height])
	if chest == Vector3.INF:
		return Vector3(reach * 0.75, aim, 0.0)
	# How far off the floor the opponent is, or below the attacker.
	var off: float = chest.y - height * CHEST
	var level: float = clampf(aim + off, aim - 0.9, aim + 0.9)
	if move.height == "low" and off >= JUMPED:
		level = clampf(off - 0.15, 0.05, aim)
	var ahead: float = maxf(chest.x - SURFACE, 0.2)
	if move.kind == "horizontal":
		# Inside the arc it sweeps and no farther than it reaches.
		var cover: float = Units.radians(float(move.cover))
		var round_to: float = clampf(atan2(chest.z, ahead), -cover, cover)
		var away: float = minf(Vector2(ahead, chest.z).length(), reach)
		return Vector3(cos(round_to) * away, level, sin(round_to) * away)
	var lane: float = float(move.cover) / Units.METER
	var at: float = minf(ahead, reach)
	at += preload("res://view/reach_in.gd").kneed(move, chest, at)
	return Vector3(at, level, clampf(chest.z, -lane, lane))


## How far above where the rules have it an up attack is drawn, so that the body
## leaves the floor and comes back gradually, not in one tick. Zero while
## the rules have it up.
static func hop(move: Dictionary, rules: Dictionary, time: float) -> float:
	var from: int = rules.combat.up_off_ground_from
	var last: int = int(move.start) + int(move.live) - 1
	var up: float = float(rules.combat.up_height) / Units.METER
	var tick: int = int(floorf(time))
	var stepped: float = lerpf(float(tick >= from and tick <= last),
			float(tick + 1 >= from and tick + 1 <= last), time - tick)
	# Only two ticks either side, so that a low is rarely seen passing under.
	var eased: float = minf(clampf((time - from + 3.0) / 3.0, 0.0, 1.0),
			clampf((last + 3.0 - time) / 3.0, 0.0, 1.0))
	return up * (eased - stepped)


# Wound up and held, then fastest into the contact on the first live tick, close
# to it for the others, carried through and brought back.
static func _cut(move: Dictionary, time: float, height: float, chest: Vector3) -> Dictionary:
	var start: float = float(move.start) - 1.0
	var end: float = start + float(move.live)
	var rest: float = float(move.total)
	var thrust: bool = Thrust.is_thrust(move)
	var wound: Dictionary = Thrust.wind_up(_stance(move, height), move, height,
			contact(move, height, chest)) if thrust else _wind_up(move, height)
	var done: Dictionary = _landed(move, height, chest, 1.0) if thrust else _finish(move, height)
	if move.direction == "air" and chest != Vector3.INF:
		var tip: float = clampf(atan2(chest.y - height * 0.73, maxf(chest.x, 0.3)), -1.2, 0.0)
		_tip(wound, height, tip)
		_tip(done, height, tip)
	# The swing begins just before the first live tick, so the hit is seen.
	var swing: float = maxf(start - 3.0, 0.0)
	if time < swing:
		# Get there quickly, then hold the wind-up so it can be read.
		return Mix.blend(guard(height), wound, clampf(time / maxf(swing * 0.55, 1.0), 0.0, 1.0))
	var length: float = maxf(float(move.reach) / Units.METER - HANDS_OUT, BLADE)
	var pose: Dictionary
	if time < start:
		var part: float = clampf((time - swing) / maxf(start - swing, 1.0), 0.0, 1.0)
		pose = _swung(move, height, chest, wound,
				pow(part, _quickening(move, height, chest, wound, start - swing)))
		# A thrust's blade is seen all the way, so it lengthens as it goes.
		pose.length = lerpf(BLADE, length, part) if thrust else length
		return pose
	var last: float = maxf(end - 1.0 - start, 1.0)
	if time <= end - 1.0:
		pose = _landed(move, height, chest, (time - start) / last)
		pose.length = length
		return pose
	# A short way back has less to carry through, and no time to stay at the end.
	var after: float = maxf(rest - end, 1.0)
	var carried: float = clampf(after * 0.5, 1.0, THROUGH)
	var through: float = clampf((time - end + 1.0) / carried, 0.0, 1.0)
	if through < 1.0:
		pose = Mix.blend(_landed(move, height, chest, 1.0), done, 1.0 - (1.0 - through) * (1.0 - through))
		pose.length = lerpf(length, BLADE, through)
		return pose
	var stays: float = after * 0.55 * clampf(after / THROUGH - 1.0, 0.0, 1.0)
	var from: float = maxf(end + stays, end - 1.0 + carried)
	return Mix.blend(done, guard(height), clampf((time - from) / maxf(end + after - from, 0.001), 0.0, 1.0))


# How sharply the swing speeds up into the contact. A wide one speeds up less,
# so that its last tick still turns no more than the eye can follow.
static func _quickening(move: Dictionary, height: float, chest: Vector3, wound: Dictionary,
		ticks: float) -> float:
	var landed: Vector3 = _landed(move, height, chest, 0.0).blade
	var from: Vector3 = (wound.blade as Vector3).normalized()
	var turn: float = from.angle_to(landed)
	if move.kind == "horizontal":
		turn = absf(atan2(from.z, from.x) - atan2(landed.z, landed.x))
	var share: float = clampf(LAST_TURN / maxf(turn, 0.01), 0.05, 0.9)
	return clampf(log(1.0 - share) / log(1.0 - 1.0 / maxf(ticks, 2.0)), 1.0, 1.5)


# The blade on the opponent. creep runs from 0 to 1 over the later live ticks,
# moving on a little the way the cut travels.
static func _landed(move: Dictionary, height: float, chest: Vector3, creep: float) -> Dictionary:
	var pose: Dictionary = _stance(move, height)
	var at: Vector3 = contact(move, height, chest)
	if Thrust.is_thrust(move):
		return Thrust.landed(pose, move, height, at, HANDS_OUT, creep)
	# A cut coming down has its hands above the spot, so the blade slopes onto
	# it and does not read as a thrust.
	var over: float = 0.2 if move.height == "low" else 0.0
	if move.kind == "vertical" and move.on_hit != "launch":
		over = 0.2
	var hands := Vector3(HANDS_OUT, clampf(at.y + over, float(pose.hip), height * 0.95), 0.04)
	if move.kind == "vertical" and move.on_hit != "launch" and move.direction != "air":
		hands = _long_arms(hands, pose, move, height, at.x)
	var from: Vector3 = hands
	if move.direction == "air":
		from = Vector3(0.0, height * 0.73, 0.0)
	var way := Vector3(maxf(at.x - from.x, 1.2 if over > 0.0 and move.direction != "air" else 0.5), at.y - from.y,
			at.z - from.z).normalized()
	if move.direction == "air":
		hands = from + way * HANDS_OUT
	var round_to: float = atan2(way.z, way.x)
	var up: float = asin(clampf(way.y, -1.0, 1.0))
	if move.kind == "horizontal":
		var cover: float = Units.radians(float(move.cover))
		round_to = clampf(round_to, -cover, cover) - 0.08 * creep
		pose.yaw = -0.05 + 0.1 * creep
		hands = Vector3(cos(round_to) * HANDS_OUT, hands.y, sin(round_to) * HANDS_OUT)
	else:
		if move.direction != "air":
			up += (0.15 if move.on_hit == "launch" else -0.12) * creep
		pose.lean = float(pose.lean) + 0.15
	pose.hand = hands
	pose.blade = _pointing(round_to, up)
	return pose


# From the wind-up to the contact, round the side or over the head as the cut
# goes, not straight across.
static func _swung(move: Dictionary, height: float, chest: Vector3, wound: Dictionary,
		part: float) -> Dictionary:
	var landed: Dictionary = _landed(move, height, chest, 0.0)
	var pose: Dictionary = Mix.blend(wound, landed, part)
	if Thrust.is_thrust(move):
		return pose
	var from: Vector3 = (wound.blade as Vector3).normalized()
	var to: Vector3 = landed.blade
	if move.kind == "horizontal":
		var round_to: float = lerpf(atan2(from.z, from.x), atan2(to.z, to.x), part)
		var out: float = lerpf(Vector2(wound.hand.x, wound.hand.z).length(), HANDS_OUT, part)
		# The hands start beside the body, not out along the blade.
		var held: float = lerpf(atan2(wound.hand.z, wound.hand.x), atan2(to.z, to.x), part)
		pose.blade = _pointing(round_to, lerpf(asin(from.y), asin(to.y), part))
		pose.hand = Vector3(cos(held) * out, pose.hand.y, sin(held) * out)
		return pose
	# Elevation in the plane of the cut: over the top, or for a rising cut under.
	var angle: float = lerpf(atan2(from.y, from.x), atan2(to.y, to.x), part)
	# A rising cut goes down round the right side, never straight down.
	var aside: float = lerpf(from.z, to.z, part)
	if move.on_hit == "launch":
		aside += maxf(-sin(angle), 0.0) * 1.2 * minf(part * 4.0, 1.0) * (1.0 - part)
	# As long in that plane as at both ends, so that the swing ends where it lands.
	var planar: float = lerpf(Vector2(from.x, from.y).length(), Vector2(to.x, to.y).length(), part)
	pose.blade = Vector3(cos(angle) * planar, sin(angle) * planar, aside).normalized()
	pose.hand.x += sin(part * PI) * CLEAR # The hands swing out round the chest, not past it.
	return pose


static func _pointing(round_to: float, up: float) -> Vector3:
	return Vector3(cos(up) * cos(round_to), sin(up), cos(up) * sin(round_to))


# Tips a pose in the air down about the shoulders, toward the opponent.
static func _tip(pose: Dictionary, height: float, angle: float) -> void:
	var pivot := Vector3(0.0, height * 0.73, 0.0)
	var tip := Basis(Vector3.BACK, angle)
	pose.hand = pivot + tip * ((pose.hand as Vector3) - pivot)
	pose.blade = tip * (pose.blade as Vector3)


static func _wind_up(move: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = _stance(move, height)
	var aim: float = height * float(AIM[move.height])
	match String(move.kind):
		"horizontal":
			# Level at the height it will strike, drawn back to the right.
			pose.hand = Vector3(0.0, aim, 0.36)
			pose.blade = DRAWN
			pose.yaw = -0.7
		"vertical":
			if move.on_hit == "launch":
				# A rising cut starts low behind. Leaning out to the side, it is
				# drawn back past the body and not down through the floor.
				pose.hand = Vector3(0.0, height * 0.4, 0.2)
				pose.blade = Vector3(-0.72, -0.62, 0.3)
			else:
				# Raised high over the head.
				pose.hand = Vector3(-0.05, float(pose.hip) + height * 0.62, 0.05)
				pose.blade = Vector3(-0.5, 0.87, 0.0)
	return pose


# Where the cut ends, past the opponent.
static func _finish(move: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = _stance(move, height)
	var aim: float = height * float(AIM[move.height])
	var angle: float
	if move.kind == "horizontal":
		angle = -Units.radians(float(move.cover))
		pose.blade = Vector3(cos(angle), 0.0, sin(angle))
		pose.hand = Vector3(cos(angle) * HANDS_OUT, aim, sin(angle) * HANDS_OUT)
		# The chest turns on with the arms, so that the hilt stays before it.
		pose.yaw = clampf(-angle, 0.6, 1.2)
		return pose
	angle = 1.2 if move.on_hit == "launch" else (-0.45 if move.height == "low" else -0.4)
	pose.blade = Vector3(cos(angle), sin(angle), 0.0)
	pose.hand = Vector3(HANDS_OUT, aim + sin(angle) * 0.25, 0.04)
	if move.kind == "vertical" and move.on_hit != "launch" and move.direction != "air":
		pose.hand = _long_arms(pose.hand, pose, move, height, INF)
	pose.lean = float(pose.lean) + 0.2
	return pose


static func _long_arms(hands: Vector3, pose: Dictionary, move: Dictionary, height: float,
		ahead: float) -> Vector3:
	var cap: float = float(pose.hip) + height * (UNDER_HIGH if move.height == "high" else UNDER)
	# No further out than leaves the blade room before a near opponent.
	return Vector3(hands.x + clampf(ahead - 0.6, 0.0, LONGER), minf(hands.y, cap), hands.z)


# Low attacks crouch from the first tick, so the height shows in the wind-up.
static func _stance(move: Dictionary, height: float) -> Dictionary:
	var pose: Dictionary = guard(height)
	if move.height == "low":
		pose.hip = height * 0.24
		pose.lean = 0.55
		pose.legs = [Vector2(1.2, -2.1), Vector2(0.55, -1.7)]
	elif move.height == "high":
		pose.hip = height * 0.47
		pose.lean = -0.05
		pose.legs = [Vector2(0.2, -0.2), Vector2(-0.2, -0.15)]
	else:
		pose.hip = height * 0.4
		pose.lean = 0.2
		pose.legs = [Vector2(0.55, -0.7), Vector2(-0.3, -0.45)]
	if move.direction == "up":
		pose.legs = [Vector2(1.0, -1.7), Vector2(0.4, -1.5)]
	return pose
