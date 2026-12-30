# The life of the finished tail, laid over whatever its pose says: a slow curve
# of its own that changes shape and height, a flick of the tip, and how the tail
# shows the state he is in. tail_answer.gd adds what his body does to it. The
# wave comes from the view's tick and the player number. For looks only.
extends RefCounted

const Answer := preload("res://view/monkey/tail_answer.gd")

## How much of the tail's own curve takes the pose's place, how wide its wave is,
## and how far it runs stretched out, lies with only the tip moving, shows a
## flick, a full Energy bar, a fighter nearly beaten, a heavy blow being wound up
## and what the body does.
enum { OWN, WIDE, RUN, TIP, FLICKS, FULL, LOW, TENSE, ANSWER }

const STANDING: Array[String] = ["idle", "guard", "step", "duck", "perch"]
## On the move the body is to lead: a third of the layer.
const MOVING: Array[String] = ["dash", "takeoff", "air", "land", "false_step"]
## Energy moves that are no attack.
const CASTS: Array[String] = ["deflect", "stone_echo"]
## On the floor the answer to the body is left out: there is nowhere to swing.
const DOWN: Array[String] = ["lie", "roll", "rise", "spring", "dazed"]
## Ticks each share takes to come or go.
const FADE: float = 8.0
const RATE: float = 60.0
## A full bar: three segments of a hundred.
const FULL_ENERGY: int = 300
## This share of the round's health or less is nearly beaten.
const BEATEN: float = 0.25
## The rise in radians at the root, the middle and the tip of each held shape.
const STRETCHED := Vector3(-0.15, 0.05, 0.45)
const SPENT := Vector3(-0.2, 0.0, 0.6)
const TAUT := Vector3(0.05, 0.45, 0.7)
const SIDE: float = 0.1
## The flick of the tip: how high in radians, its quick way out and slow way back
## in ticks, and how often it comes.
const FLICK: float = 0.8
const OUT: float = 7.0
const BACK: float = 30.0
const EVERY: int = 300
const UNEVEN: int = 120

var player: int = 0
var answer := Answer.new()
var _now := PackedFloat32Array()
var _time: float = -INF
var _best: int = 0
var _heavy: bool = false
## The rise at the root, the middle and the tip in the picture being drawn.
var _curve := Vector3.ZERO
var _wave: float = 0.0
var _flick: float = 0.0


func reset() -> void:
	_now = PackedFloat32Array()
	_time = -INF
	_best = 0
	_heavy = false
	answer.reset()


## Call once a picture. move is the attack being made or {}, body the fighter's
## place in the world and hips how high they are above it.
func see(fighter: Dictionary, clock: float, move: Dictionary, body: Transform3D,
		hips: float) -> void:
	var wanted: PackedFloat32Array = _wanted(fighter, move)
	var ticks: float = clampf(clock - _time, 0.0, 6.0)
	if _now.is_empty() or clock < _time:
		_now = wanted
	else:
		for k: int in _now.size():
			_now[k] = move_toward(_now[k], wanted[k], ticks / FADE)
	_time = clock
	var heavy: bool = String(move.get("on_hit", "")) == "heavy" \
			and int(fighter.attack_tick) < int(move.start)
	answer.see(fighter, clock, body, hips)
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
	out[ANSWER] = 0.0 if action in DOWN else (0.3 if attack else 1.0)
	out[TIP] = 1.0 if action == "lie" else 0.0
	out[FULL] = 1.0 if int(fighter.get("energy", 0)) >= FULL_ENERGY else 0.0
	out[LOW] = 1.0 if int(fighter.get("health", _best)) <= _best * BEATEN else 0.0
	out[WIDE] = 1.0
	if attack:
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
	elif action in MOVING:
		out[OWN] = 1.0 / 3.0
	elif action in CASTS:
		out[OWN] = 0.2
	return out


# The curve, the side wave and the flick at this tick.
func _shape(clock: float) -> void:
	var t: float = clock / RATE + player * 17.3
	# Slow and uneven: high and low, both within about six seconds.
	var drift: float = 0.85 * sin(TAU * t / 5.6) + 0.15 * sin(TAU * t / 8.9 + 2.0)
	var tip: float = 0.6 * sin(TAU * t / 3.3 + 1.0) + 0.4 * sin(TAU * t / 4.7)
	var wide: float = _now[WIDE] * (1.0 + 0.2 * _now[FULL]) * (1.0 - 0.6 * _now[LOW])
	drift *= wide
	tip *= wide
	# The tip goes against the middle, so that the tail is now and then an S.
	_curve = Vector3(-0.05 + 0.2 * drift, 0.45 + 0.75 * drift - 0.1 * tip,
			minf(1.15 - 0.85 * drift + 1.1 * tip, 2.1))
	_curve += Vector3(0.0, 0.1, 0.15) * _now[FULL]
	_curve = _curve.lerp(STRETCHED + Vector3(0.0, 0.2 * drift, 0.3 * tip), _now[RUN])
	_curve = _curve.lerp(SPENT + Vector3(0.0, 0.15 * drift, 0.2 * tip), _now[LOW])
	_curve = _curve.lerp(TAUT, _now[TENSE])
	_wave = TAU * t / 3.7 + 0.7
	# One flick in every slot of EVERY ticks, somewhere in it.
	var slot: int = floori(clock / EVERY)
	var start: float = float(slot * EVERY + posmod(hash(Vector2i(slot, player)), UNEVEN))
	var into: float = clock - start
	_flick = smoothstep(0.0, OUT, into) * (1.0 - smoothstep(OUT, OUT + BACK, into))


## The rise and swing at this far along the tail, root 0 and tip 1, from those
## its pose has there.
func bend(along: float, posed: Vector2) -> Vector2:
	if _now.is_empty():
		return posed
	var back: float = 1.0 - along
	var own: float = _curve.x * back * back + 2.0 * _curve.y * back * along \
			+ _curve.z * along * along
	var out := Vector2(lerpf(posed.x, own, _now[OWN]), posed.y)
	out.y += SIDE * along * sin(_wave - 2.5 * along) * _now[OWN] * _now[WIDE]
	var end: float = smoothstep(0.55, 1.0, along)
	out.x += FLICK * end * _flick * _now[FLICKS] * (1.0 - _now[LOW])
	# Lying, only the tip lifts, never into the floor.
	out.x += 0.25 * end * _now[TIP] * (1.0 + sin(_wave * 1.3))
	# Root first and tip last, and more of it toward the tip.
	return out + answer.at(along) * (0.25 + 0.75 * along) * _now[ANSWER]
