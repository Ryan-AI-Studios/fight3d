# The ready bounce: standing in a match a fighter is light on the balls of his
# feet, going forward and back, with his chest and weapon alive. This says how
# far from the ready stance he is at a tick; model/bounce_layer.gd draws it over
# the pose once it is solved. For looks only.
extends RefCounted

const Reactions := preload("res://sim/reactions.gd")
const Throws := preload("res://sim/throws.gd")
const Actions := preload("res://sim/actions.gd")

## What has him off his feet, or in the other's hands.
const OFF_FEET: Array[String] = [Reactions.LAUNCHED, Reactions.FALL, Reactions.LIE,
		Reactions.ROLL, Reactions.RISE, Reactions.SPRING, Throws.HELD, Actions.AIR]

## What lay() gives: meters forward and up of the hips, the chest's extra lean,
## turn and roll in radians, how far the leading and the back heel are turned up,
## and meters both feet are forward and off the floor.
enum { FORE, UP, LEAN, TURN, ROLL, HEEL, HEEL2, TRAVEL, AIR, COUNT }

## Ticks a beat takes, meters the hips go each way forward and back and up and
## down, how far the back and the front heel come off the floor, how far both
## feet travel in a hop or a glide, how high they leave the floor for it, and
## the chest's lean in radians.
const SPRINGY: Dictionary = {"beat": 28.0, "fore": 0.065, "up": 0.015, "heel": [0.04, 0.035],
		"travel": 0.055, "air": 0.02, "lean": 0.04}
const COILED: Dictionary = {"beat": 40.0, "fore": 0.045, "up": 0.0075, "heel": [0.035, 0.01],
		"travel": 0.05, "air": 0.0, "lean": 0.0}
## The chest's turn and roll and a slip of the head, in radians.
const SWING: float = 0.06
const ROCK: float = 0.025
const SLIP: float = 0.07
## Ticks the chest is behind the hips.
const BEHIND: float = 4.0
## The body is drawn no further than this from where the game has it.
const FURTHEST: float = 0.07
## Ticks to come in after a move, or after a blow has been taken, and to go as
## he steps off or is hit.
const IN: float = 15.0
const IN_HIT: float = 10.0
const OUT: float = 14.0
## Ticks into a strike by which it is gone, fewer for one that touches sooner
## than twice this.
const STRIKING: float = 4.0
## The hips' rise and the second heel leave on a strike's first tick: kept, they
## would swing a straightening knee further than the strike itself does.
const AT_ONCE: Array[int] = [UP, HEEL2]
## After a step this many ticks, and at half.
const STEPPED: float = 30.0
## Holding Guard the bounce all but stops.
const BRACED: float = 0.15
## This share of the round's health or less is nearly beaten.
const BEATEN: float = 0.25
## From the ankle to the ball of the foot, along the floor, in meters.
const SOLE: float = 0.13

## How much of the table above and below is drawn. The owner chose a quarter on
## 30 December 2026, halfway between today and the lighter one he was shown. It
## is laid over his own breathing and shift of weight, which keep their size.
static var amount: float = 0.25

var _share: float
var _heels: float
var _tired: float
var _time: float
var _moved: float
# What he last did was take a blow.
var _hit: bool
var _best: int
# Where in the bounce he is. It stands still while the bounce goes out, so
# that a move starts from a body that is not on its way anywhere.
var _at: float
# What was last given, and what a strike began with.
var _last: PackedFloat32Array
var _from: PackedFloat32Array
var _struck: float


func _init() -> void:
	reset()


func reset() -> void:
	_share = 0.0
	_heels = 0.0
	_tired = 0.0
	_time = -INF
	_moved = -INF
	_hit = false
	_best = 0
	_at = 0.0
	_last = _none()
	_from = _none()
	_struck = INF


## How far from the ready stance he is at this tick. clock is the view's, and
## attack_time the ticks into an attack that first touches at start.
func lay(fighter: Dictionary, springy: bool, clock: float, attack_time: float,
		start: float) -> PackedFloat32Array:
	# A scene has its own poses.
	if fighter.get("scene", false):
		reset()
		return _none()
	_best = maxi(_best, int(fighter.get("health", 0)))
	var action: String = fighter.action
	var ticks: float = clock - _time
	if ticks < 0.0 or ticks > 12.0:
		# A round's start, or time gone back: nothing is remembered.
		var best: int = _best
		reset()
		_best = best
		ticks = -1.0
	_time = clock
	# Off his feet or thrown it is gone on that very tick: easing out under it
	# would leave the hair swinging on from how he happened to stand.
	if int(fighter.get("y", 0)) != 0 or action in OFF_FEET:
		_share = 0.0
		_heels = 0.0
		_at = clock
		_moved = clock
		_hit = false
		_struck = INF
		_last = _none()
		return _last
	if fighter.attack != "":
		# A strike is solved from the plain stance. What was drawn over it goes
		# before it can touch, evenly but for those two.
		if attack_time < _struck:
			_from = _last
		_struck = attack_time
		_moved = clock
		_hit = false
		_share = 0.0
		_heels = 0.0
		var past: float = clampf(attack_time / minf(STRIKING, maxf(floorf(start * 0.5), 1.0)),
				0.0, 1.0)
		_last = _none()
		for i: int in COUNT:
			_last[i] = 0.0 if i in AT_ONCE else _from[i] * (1.0 - past)
		return _last
	_struck = INF
	var free: bool = int(fighter.get("y", 0)) == 0
	if not free or action != "idle" and action != "guard":
		_moved = clock
		_hit = action in ["stagger", "blockstun"]
	var wanted: float = 0.0
	if free and action == "idle":
		wanted = 0.5 if clock - _moved < STEPPED else 1.0
	elif free and action == "guard":
		wanted = BRACED
	var light: float = 1.0 if free and action in ["idle", "guard"] else 0.0
	var tired: float = 1.0 if int(fighter.get("health", _best)) <= _best * BEATEN else 0.0
	if ticks < 0.0:
		_share = wanted
		_heels = light
		_tired = tired
		_at = clock
		ticks = 0.0
	if wanted > 0.0:
		_at += ticks
	var come: float = IN_HIT if _hit else IN
	_share = move_toward(_share, wanted, ticks / (come if wanted > _share else OUT))
	_heels = move_toward(_heels, light, ticks / (come if light > _heels else OUT))
	# Back in full, the blow he took is behind him.
	if _share >= 1.0:
		_hit = false
	_tired = move_toward(_tired, tired, ticks / IN)
	_last = _none()
	if _share <= 0.0 and _heels <= 0.0:
		_at = clock
		return _last
	_beaten(action, SPRINGY if springy else COILED, int(fighter.get("who", 0)), wanted)
	for i: int in COUNT:
		_last[i] *= amount
	_last[FORE] = clampf(_last[FORE], -FURTHEST, FURTHEST)
	return _last


func _beaten(action: String, of: Dictionary, side: int, wanted: float) -> void:
	var t: float = _at + side * 977.0
	# Now and then a longer rest.
	var rest: float = 1.0 - 0.75 * _bump(fposmod(t + 140.0, 370.0) / 70.0)
	# Off and on without a corner.
	var share: float = smoothstep(0.0, 1.0, _share)
	var heels: float = smoothstep(0.0, 1.0, _heels)
	var size: float = share * rest * (1.0 - _tired)
	var now: float = _beat(t, of.beat)
	var later: float = _beat(t - BEHIND, of.beat)
	# Every second or third beat both feet go out and come back: a hop for the
	# springy one, in the air both ways, and a glide for the other.
	var whole: int = floori(now)
	var travel: float = 0.0
	var air: float = 0.0
	if posmod(hash(Vector2i(whole, side)), 5) < 2:
		# Only when he stands at ease, and coming in with the rest of it.
		var at_ease: float = size * clampf(share * 2.0 - 1.0, 0.0, 1.0) * signf(wanted)
		var part: float = now - whole
		if float(of.air) > 0.0:
			travel = float(of.travel) * at_ease \
					* (smoothstep(0.05, 0.4, part) - smoothstep(0.55, 0.9, part))
			air = float(of.air) * at_ease \
					* (_bump((part - 0.05) / 0.35) + _bump((part - 0.55) / 0.35))
		else:
			travel = float(of.travel) * at_ease * _bump(part)
	var round_to: float = TAU * now
	var chest: float = TAU * later
	# Breathing takes the bounce's place in one nearly beaten.
	var breath: float = sin(TAU * t / 75.0) * _tired * share
	_last[FORE] = float(of.fore) * size * sin(round_to) + travel
	_last[UP] = float(of.up) * size * cos(round_to * 2.0) \
			- (0.03 * _tired + 0.015 * (1.0 if action == "guard" else 0.0)) * share
	_last[LEAN] = float(of.lean) * size * sin(chest) + 0.04 * breath
	_last[TURN] = SWING * size * sin(chest * 0.5 + 1.0)
	# Turn and roll do not fit each other, so the weapon's point draws an uneven loop.
	var slip: float = _bump(fposmod(t + 60.0, 263.0) / 40.0)
	_last[ROLL] = ROCK * size * sin(TAU * t / 53.0) + SLIP * share * slip \
			* (1.0 if posmod(floori((t + 60.0) / 263.0), 2) == 0 else -1.0)
	for i: int in 2:
		# The leading foot first: up on the balls as the weight leaves it.
		var lift: float = float(of.heel[1 - i]) * heels * (1.0 - 0.6 * _tired) \
				* (0.7 + 0.3 * sin(round_to + PI * i) * rest)
		_last[HEEL + i] = asin(clampf(lift / SOLE, 0.0, 0.5))
	_last[TRAVEL] = travel
	_last[AIR] = air


static func _none() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(COUNT)
	return out


# Beats gone by at this tick: two slow sways that do not fit it keep any two
# from being the same length.
static func _beat(t: float, ticks: float) -> float:
	return t / ticks + 0.13 * sin(TAU * t / 211.0) + 0.08 * sin(TAU * t / 97.0 + 2.0)


# 0 outside, rising to 1 halfway from 0 to 1.
static func _bump(part: float) -> float:
	return pow(sin(PI * part), 2.0) if part > 0.0 and part < 1.0 else 0.0
