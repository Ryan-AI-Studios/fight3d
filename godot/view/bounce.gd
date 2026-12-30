# The ready bounce: standing in a match a fighter is light on the balls of his
# feet, going forward and back, with his shoulders and weapon alive. One layer
# over the ready stance, from the view's tick and which side he is on. For looks
# only.
extends RefCounted

## Ticks a beat takes, meters the hips go each way forward and back and up and
## down, how far the back and the front heel come off the floor, how far both
## feet travel in a hop or a glide, and how high they leave the floor for it.
const SPRINGY: Dictionary = {"beat": 28.0, "fore": 0.065, "up": 0.015, "heel": [0.04, 0.035],
		"travel": 0.055, "air": 0.02, "lean": 0.04}
const COILED: Dictionary = {"beat": 40.0, "fore": 0.045, "up": 0.0075, "heel": [0.035, 0.01],
		"travel": 0.05, "air": 0.0,
		# A lean of the chest over his hips is a new reach for his drawn arms,
		# which jump from one answer to another.
		"lean": 0.0}
## The trunk's turn and roll and a slip of the head, in radians. Each fighter's
## lean is with his own.
const TURN: float = 0.06
const ROLL: float = 0.025
const SLIP: float = 0.07
## Ticks the chest is behind the hips.
const BEHIND: float = 4.0
## The body is drawn no further than this from where the game has it.
const FURTHEST: float = 0.07
## Ticks to come in after a move, or after a blow has been taken, to go as he
## steps off or is hit, and to be
## out of a strike's way: gone long before it can touch.
const IN: float = 15.0
const IN_HIT: float = 10.0
const OUT: float = 14.0
const STRIKING: float = 4.0
## This much of his own slow shift of weight gives way to the bounce.
const OWN_SHIFT: float = 0.7
## After a step this many ticks, and at half.
const STEPPED: float = 30.0
## Holding Guard the bounce all but stops.
const BRACED: float = 0.15
## This share of the round's health or less is nearly beaten.
const BEATEN: float = 0.25
## From the ankle to the ball of the foot, along the floor, in meters.
const SOLE: float = 0.13

## How much of the table is drawn, for looking at it lighter.
static var amount: float = 1.0

## For each foot its number and how far it turns about its ball, heel up; or
## nothing. The drawn fighter does it, from joints().
var turned: Array[Vector3] = []
var _slide: Vector3 = Vector3.ZERO

var _share: float = 0.0
var _heels: float = 0.0
var _tired: float = 0.0
var _time: float = -INF
# Where in the bounce he is. It stands still while the bounce goes out, so
# that a move starts from a body that is not on its way anywhere.
var _at: float = 0.0
# What of his own slow shift of weight the bounce takes the place of.
var _give: float = 0.0
var _moved: float = -INF
# What he last did was take a blow.
var _hit: bool = false
var _best: int = 0


## Lays the bounce over the shape about to be posed. own is his numbers and
## clock the view's tick, without which nothing is laid: no scene or copy has one.
func lay(shape: Dictionary, fighter: Dictionary, own: Dictionary, clock: float) -> void:
	turned = []
	_slide = Vector3.ZERO
	if clock == -INF:
		return
	var side: int = fighter.who
	var springy: bool = own.name == "Shihou"
	_best = maxi(_best, int(fighter.get("health", 0)))
	var action: String = fighter.action
	var ticks: float = clock - _time
	var anew: bool = ticks < 0.0 or ticks > 12.0
	if anew:
		# A round's start, or time gone back: nothing is remembered.
		_moved = -INF
	var free: bool = fighter.attack == "" and int(fighter.y) == 0
	if not free or action != "idle" and action != "guard":
		_moved = clock
		_hit = action in ["stagger", "blockstun"]
	var come: float = IN_HIT if _hit else IN
	var wanted: float = 0.0
	if free and action == "idle":
		wanted = 0.5 if clock - _moved < STEPPED else 1.0
	elif free and action == "guard":
		wanted = BRACED
	var light: float = 1.0 if free and action in ["idle", "guard"] else 0.0
	var tired: float = 1.0 if int(fighter.get("health", _best)) <= _best * BEATEN else 0.0
	if anew:
		_share = wanted
		_heels = light
		_tired = tired
		_at = clock
		ticks = 0.0
	if wanted > 0.0:
		_at += ticks
	var out: float = OUT if fighter.attack == "" else STRIKING
	_share = move_toward(_share, wanted, ticks / (come if wanted > _share else out))
	_heels = move_toward(_heels, light, ticks / (come if light > _heels else out))
	_tired = move_toward(_tired, tired, ticks / IN)
	_time = clock
	if _share <= 0.0 and _heels <= 0.0:
		_at = clock
		return
	var of: Dictionary = SPRINGY if springy else COILED
	var t: float = _at + side * 977.0
	# Now and then a longer rest.
	var rest: float = 1.0 - 0.75 * _bump(fposmod(t + 140.0, 370.0) / 70.0)
	# Off and on without a corner.
	var share: float = smoothstep(0.0, 1.0, _share)
	var heels: float = smoothstep(0.0, 1.0, _heels)
	if fighter.attack != "":
		# Into a strike it hardly gives at first: the first step is the strike's.
		share = 1.0 - pow(1.0 - _share, 3.0)
		heels = 1.0 - pow(1.0 - _heels, 3.0)
	var size: float = amount * share * rest * (1.0 - _tired)
	var now: float = _beat(t, of.beat)
	var later: float = _beat(t - BEHIND, of.beat)
	# Every second or third beat both feet go out and come back: a hop for the
	# springy one, in the air both ways, and a glide for the other.
	var whole: int = floori(now)
	var travel: float = 0.0
	var air: float = 0.0
	if posmod(hash(Vector2i(whole, side)), 5) < 2:
		# Only when he stands at ease, and coming in with the rest of it.
		var at_ease: float = size * clampf(share * 2.0 - 1.0, 0.0, 1.0)
		var part: float = now - whole
		if float(of.air) > 0.0:
			travel = float(of.travel) * at_ease \
					* (smoothstep(0.05, 0.4, part) - smoothstep(0.55, 0.9, part))
			air = float(of.air) * at_ease \
					* (_bump((part - 0.05) / 0.35) + _bump((part - 0.55) / 0.35))
		else:
			travel = float(of.travel) * at_ease * _bump(part)
	var round_to: float = TAU * now
	var fore: float = float(of.fore) * size * sin(round_to) + travel
	var stood := Vector2(shape.get("drive", 0.0), shape.hip)
	if wanted > 0.0:
		_give = stood.x * OWN_SHIFT
	# Added to whatever pose this is, so that a move's own way stays its own.
	shape.drive = stood.x + clampf(fore - _give * share, -FURTHEST, FURTHEST)
	# Breathing takes the bounce's place in one nearly beaten.
	var breath: float = sin(TAU * t / 75.0) * _tired * share
	shape.hip = float(shape.hip) + float(of.up) * size * cos(round_to * 2.0) \
			- (0.03 * _tired + 0.015 * (1.0 if action == "guard" else 0.0)) * share
	var chest: float = TAU * later
	var was: Basis = _trunk(shape)
	shape.lean = float(shape.lean) + float(of.lean) * size * sin(chest) + 0.04 * breath
	shape.yaw = float(shape.get("yaw", 0.0)) + TURN * size * sin(chest * 0.5 + 1.0)
	var slip: float = _bump(fposmod(t + 60.0, 263.0) / 40.0)
	# Turn and roll do not fit each other, so the weapon's point draws an uneven loop.
	shape.tilt = float(shape.get("tilt", 0.0)) + ROLL * size * sin(TAU * t / 53.0) \
			+ SLIP * amount * share * slip \
			* (1.0 if posmod(floori((t + 60.0) / 263.0), 2) == 0 else -1.0)
	# The arms and the weapon ride the chest as one piece, with no float of their
	# own: the drawn arms are asked for the same reach as when he stands still,
	# and a changed one makes them jump.
	var turn: Basis = _trunk(shape) * was.inverse()
	var sway: float = shape.get("sway", 0.0)
	var from := Vector3(stood.x, stood.y, sway)
	var to := Vector3(shape.drive, shape.hip, sway)
	shape.hand = to + turn * ((shape.hand as Vector3) - from)
	if shape.has("off_hand"):
		shape.off_hand = to + turn * ((shape.off_hand as Vector3) - from)
	shape.blade = turn * (shape.blade as Vector3).normalized()
	var stands: bool = shape.has("feet")
	var feet: Array = []
	for i: int in 2:
		# The leading foot first: up on the balls as the weight leaves it.
		var lift: float = float(of.heel[1 - i]) * amount * heels * (1.0 - 0.6 * _tired) \
				* (0.7 + 0.3 * sin(round_to + PI * i) * rest)
		# Which foot, and how far it turns about its ball: the drawn fighter does it.
		turned.append(Vector3(i, asin(clampf(lift / SOLE, 0.0, 0.5)), 0.0))
		if stands:
			feet.append((shape.feet[i] as Vector3) + Vector3(travel, air, 0.0))
	if stands:
		shape.feet = feet
	elif fighter.attack != "":
		# A strike's legs hang from its hips, which are still a little off: the
		# feet stay where they stood until the bounce has gone.
		_slide = Vector3(travel - (to.x - from.x), air - (to.y - from.y), 0.0)


## After the pose is on the figure, which has its legs from angles.
func legs(body: Node3D) -> void:
	if _slide == Vector3.ZERO:
		return
	for i: int in 2:
		var foot: Node3D = body._feet[i]
		var faced: Basis = body._thighs[i].basis * body._shins[i].basis * foot.basis
		var there: Vector3 = body.ankle(i) + _slide
		body._reach(i, there, body._knee_way(i, there, 0.0))
		foot.basis = (body._thighs[i].basis * body._shins[i].basis).inverse() * faced


# The way the trunk faces, as stand_in.gd puts it together.
static func _trunk(shape: Dictionary) -> Basis:
	return Basis(Vector3.BACK, float(shape.get("recline", 0.0))) \
			* Basis(Vector3.RIGHT, float(shape.get("tilt", 0.0))) \
			* Basis(Vector3.UP, float(shape.get("twist", 0.0)) + float(shape.get("yaw", 0.0))) \
			* Basis(Vector3.BACK, -float(shape.lean))


# Beats gone by at this tick: two slow sways that do not fit it keep any two
# from being the same length.
static func _beat(t: float, ticks: float) -> float:
	return t / ticks + 0.13 * sin(TAU * t / 211.0) + 0.08 * sin(TAU * t / 97.0 + 2.0)


# 0 outside, rising to 1 halfway from 0 to 1.
static func _bump(part: float) -> float:
	return pow(sin(PI * part), 2.0) if part > 0.0 and part < 1.0 else 0.0
