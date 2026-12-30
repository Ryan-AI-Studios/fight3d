# The life of the finished tail, laid over whatever its pose says: a slow curve
# of its own that changes shape and height, a flick of the tip, and how the tail
# shows the state he is in. tail_answer.gd adds what his body does to it. The
# wave comes from the view's tick and the player number. For looks only.
extends RefCounted

const Answer := preload("res://view/monkey/tail_answer.gd")

## How much of the tail's own curve takes the pose's place, how wide its wave is,
## and how far it runs stretched out, lies with only the tip moving, shows a
## flick, a full Energy bar, a fighter nearly beaten, a heavy blow being wound up,
## a run away from the opponent, being up on his staff and what the body does.
enum { OWN, WIDE, RUN, TIP, FLICKS, FULL, LOW, TENSE, BACK_AWAY, HANG, ANSWER }

const STANDING: Array[String] = ["idle", "guard", "step", "duck"]
## On the move the body is to lead: a third of the layer.
const MOVING: Array[String] = ["dash", "takeoff", "air", "land", "false_step"]
## Energy moves that are no attack.
const CASTS: Array[String] = ["deflect", "stone_echo"]
## Thrown through the air, the pose is to lead and the body's answer only helps.
const THROWN: Array[String] = ["launched", "fall"]
## On the floor the answer to the body is left out: there is nowhere to swing.
const DOWN: Array[String] = ["lie", "roll", "rise", "spring", "dazed"]
## Ticks each share takes to come or go.
const FADE: float = 8.0
## The curl over his back swings the whole tail, so it takes longer.
const CURLING: float = 18.0
const RATE: float = 60.0
## A full bar: three segments of a hundred.
const FULL_ENERGY: int = 300
## This share of the round's health or less is nearly beaten.
const BEATEN: float = 0.25
## The rise in radians at the root, the middle and the tip of each held shape.
const STRETCHED := Vector3(-0.15, 0.05, 0.45)
const SPENT := Vector3(-0.2, 0.0, 0.6)
const TAUT := Vector3(0.05, 0.45, 0.7)
## Running away: left behind, so pressed in toward him and curled over his back.
const PRESSED := Vector3(0.45, 1.45, 2.55)
## Backward speed in meters a tick that counts as running away.
const AWAY: float = 0.02
## Places along the tail where what is added to the curve is worked out, once a
## picture.
const KNOTS: int = 12
## With his hips turned over, as in a rolling blow, the body's answer goes out,
## and so does the curve in an attack: either would fold the tail into him. This
## is how much they still point up when all of both is back.
const UPRIGHT: float = 0.5
const SIDE: float = 0.1
## The flick of the tip: how high in radians, its quick way out and slow way back
## in ticks, and how often it comes.
const FLICK: float = 0.8
const OUT: float = 7.0
const BACK: float = 30.0
const EVERY: int = 300
const UNEVEN: int = 120
## On his staff it hangs as the pose has it, a counterweight: the swing and the
## lazy curl of the tip in radians, and how often the curl comes, in ticks.
const COUNTER: float = 0.25
const CURL: float = 0.8
const CURLS: int = 330

var player: int = 0
var answer := Answer.new()
## On the floor or getting up from it.
var floored: bool = false
var _clear: float = 1.0
var _striking: bool = false
var _now := PackedFloat32Array()
var _time: float = -INF
var _best: int = 0
var _heavy: bool = false
## The rise at the root, the middle and the tip in the picture being drawn.
var _curve := Vector3.ZERO
var _added := PackedVector2Array()


func reset() -> void:
	_now = PackedFloat32Array()
	_time = -INF
	_heavy = false
	floored = false
	answer.reset()


## The view's tick as last seen.
func clock() -> float:
	return _time


## Call once a picture. move is the attack being made or {}, body the fighter's
## place in the world and hips where they are and how they are turned on him.
func see(fighter: Dictionary, clock: float, move: Dictionary, body: Transform3D,
		hips: Transform3D) -> void:
	floored = fighter.action in DOWN
	_clear = smoothstep(-0.2, UPRIGHT, hips.basis.y.normalized().y)
	_striking = fighter.attack != ""
	answer.see(fighter, clock, body, hips.origin)
	var wanted: PackedFloat32Array = _wanted(fighter, move)
	var ticks: float = clampf(clock - _time, 0.0, 6.0)
	if _now.is_empty() or clock < _time:
		_now = wanted
	else:
		for k: int in _now.size():
			_now[k] = move_toward(_now[k], wanted[k],
					ticks / (CURLING if k == BACK_AWAY else FADE))
	_time = clock
	var heavy: bool = String(move.get("on_hit", "")) == "heavy" \
			and int(fighter.attack_tick) < int(move.start)
	if _heavy and not heavy:
		# Let go.
		answer.kick(Vector2(-0.05, 0.02 if player == 0 else -0.02))
	_heavy = heavy
	_shape(clock)


# What each share is to be for the fighter as he is now.
func _wanted(fighter: Dictionary, move: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(ANSWER + 1)
	_best = maxi(_best, int(fighter.get("health", 0)))
	if fighter.get("scene", false):
		return out
	var action: String = fighter.action
	var attack: bool = fighter.attack != ""
	out[ANSWER] = 0.0 if action in DOWN else (0.3 if attack or action in THROWN else 1.0)
	out[TIP] = 1.0 if action == "lie" else 0.0
	out[FULL] = 1.0 if int(fighter.get("energy", 0)) >= FULL_ENERGY else 0.0
	out[LOW] = 1.0 if int(fighter.get("health", _best)) <= _best * BEATEN else 0.0
	out[WIDE] = 1.0
	if int(fighter.get("perch", 0)) > 0:
		# The pose leads up there, in a blow and out of one.
		out[HANG] = 0.0 if attack else 1.0
		out[ANSWER] = 0.3
	elif attack:
		# A fifth in the wind-up and none from just before the blow lands.
		if not move.is_empty() and int(fighter.attack_tick) < int(move.start) - 2:
			out[OWN] = 0.2
			if String(move.get("on_hit", "")) == "heavy":
				out[OWN] = 0.5
				out[WIDE] = 0.0
				out[TENSE] = 1.0
	elif action in STANDING:
		out[OWN] = 1.0
		out[FLICKS] = 1.0
	elif action == "run":
		out[OWN] = 1.0
		out[WIDE] = 1.0 / 3.0
		out[RUN] = 1.0
		out[BACK_AWAY] = 1.0 if answer.forward() < -AWAY else 0.0
	elif action in MOVING:
		out[OWN] = 1.0 / 3.0
	elif action in CASTS:
		out[OWN] = 0.2
	return out


# The curve at this tick, and what is added to it along the tail.
func _shape(clock: float) -> void:
	var t: float = clock / RATE + player * 17.3
	# No rise is as long or as high as the one before it, and high and low both
	# still come within about seven seconds.
	var slow: float = t + 0.6 * sin(TAU * t / 13.7)
	var height: float = 0.95 + 0.2 * sin(TAU * t / 9.1 + 1.0)
	var drift: float = clampf(height * sin(TAU * slow / 5.6)
			+ 0.15 * sin(TAU * t / 8.9 + 2.0), -1.0, 1.0)
	var tip: float = 0.6 * sin(TAU * t / 3.3 + 1.0) + 0.4 * sin(TAU * t / 4.7)
	var wide: float = _now[WIDE] * (1.0 + 0.2 * _now[FULL]) * (1.0 - 0.6 * _now[LOW])
	drift *= wide
	tip *= wide
	# The tip goes against the middle, so that the tail is now and then an S.
	_curve = Vector3(-0.05 + 0.2 * drift, 0.45 + 0.75 * drift - 0.1 * tip,
			minf(1.15 - 0.85 * drift + 1.1 * tip, 2.1))
	_curve += Vector3(0.0, 0.1, 0.15) * _now[FULL]
	_curve = _curve.lerp(STRETCHED + Vector3(0.0, 0.2 * drift, 0.3 * tip), _now[RUN])
	# The tip nods with his steps.
	_curve = _curve.lerp(PRESSED + Vector3(0.0, 0.1, 0.35) * answer.beat(), _now[BACK_AWAY])
	_curve = _curve.lerp(SPENT + Vector3(0.0, 0.15 * drift, 0.2 * tip), _now[LOW])
	_curve = _curve.lerp(TAUT, _now[TENSE])
	var wave: float = TAU * t / 3.7 + 0.7
	# One flick in every slot of EVERY ticks, somewhere in it.
	var slot: int = floori(clock / EVERY)
	var start: float = float(slot * EVERY + posmod(hash(Vector2i(slot, player)), UNEVEN))
	var into: float = clock - start
	var flick: float = FLICK * _now[FLICKS] * (1.0 - _now[LOW]) \
			* smoothstep(0.0, OUT, into) * (1.0 - smoothstep(OUT, OUT + BACK, into))
	# Lying, only the tip lifts, never into the floor.
	var lift: float = 0.25 * _now[TIP] * (1.0 + sin(wave * 1.3))
	var sway: float = SIDE * _now[OWN] * _now[WIDE]
	var counter: float = COUNTER * _now[HANG] * sin(TAU * t / 4.3)
	var nod: float = 0.4 * COUNTER * _now[HANG] * sin(TAU * t / 6.1 + 1.0)
	var lazy: float = fposmod(clock + player * 170.0, CURLS)
	var curl: float = CURL * _now[HANG] * smoothstep(0.0, 45.0, lazy) \
			* (1.0 - smoothstep(60.0, 120.0, lazy))
	_added.resize(KNOTS + 1)
	for k: int in KNOTS + 1:
		var along: float = float(k) / KNOTS
		# Root first and tip last, and more of the body's answer toward the tip.
		var add: Vector2 = answer.at(along) * (0.25 + 0.75 * along) * _now[ANSWER] * _clear
		add.x += (flick + lift) * smoothstep(0.55, 1.0, along)
		add.y += sway * along * sin(wave - 2.5 * along)
		# The lower third moves most.
		var end: float = smoothstep(0.35, 1.0, along)
		add.x += nod * end + curl * smoothstep(0.65, 1.0, along)
		add.y += counter * end
		_added[k] = add


## The rise and swing at this far along the tail, root 0 and tip 1, from those
## its pose has there.
func bend(along: float, posed: Vector2) -> Vector2:
	if _now.is_empty():
		return posed
	var back: float = 1.0 - along
	var own: float = _curve.x * back * back + 2.0 * _curve.y * back * along \
			+ _curve.z * along * along
	var place: float = along * KNOTS
	var k: int = mini(int(place), KNOTS - 1)
	var add: Vector2 = _added[k].lerp(_added[k + 1], place - k)
	var share: float = _now[OWN] * (_clear if _striking else 1.0)
	return Vector2(lerpf(posed.x, own, share) + add.x, posed.y + add.y)
