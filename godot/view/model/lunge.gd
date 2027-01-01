# The model's sword is one length, so where a cut lands farther than its arms can
# take it, the whole fighter steps in: the hips toward it and each foot lifted
# before it goes. What has been stepped is kept and only ever changes little by
# little, so a move cut short or followed by another carries on from there.
extends RefCounted

const ChaseStep := preload("res://view/model/chase_step.gd")
const Reel := preload("res://view/model/reel.gd")
const Struck := preload("res://view/model/struck.gd")
const ReachIn := preload("res://view/reach_in.gd")
const Units := preload("res://view/units.gd")

## A blow this far ahead or farther is stepped into.
const FROM: float = 1.7
const MOST: float = 1.0
## Moves that are lunges whatever the distance: they step at least this far, as
## long as there is this much room left before the opponent.
const LUNGES: Array[String] = ["Long Thrust", "Storm Lunge"]
const DEEP: float = 0.55
const ROOM: float = 1.2
## The rear foot follows by what the step has beyond this.
const SPREAD: float = 0.4
## How far the hips drop over a full step.
const DROP: float = 0.2
## The most the hips, a foot and a foot's height change in one tick, and how high
## a foot is before it goes anywhere.
const PER_TICK: float = 0.11
const FOOT: float = 0.2
const RISE: float = 0.04
const LIFT: float = 0.08
## Where along the blade, from the hand, a blow aims to meet the body, and the
## most the hand draws back for one nearer than that.
const SWEET: float = 0.75
const BACK: float = 0.0
## Moves made with the sword hand alone, how far the trunk turns to send it and
## how much of that a tick may add.
const ONE_HANDED: Array[String] = ["Storm Lunge"]
const TURN: float = 0.45
const TURN_PER_TICK: float = 0.2

## How far the hips, the front foot and the rear foot have stepped, in meters,
## and how high each foot is.
var hips: float = 0.0
var feet: Array[float] = [0.0, 0.0]
var lifts: Array[float] = [0.0, 0.0]
var one_handed: bool = false
## How far a hand that was let go is on its way back to the hilt, by the attack
## time alone: 0 before, 1 once back until the strike ends. It sets out before
## one_handed ends, or the chest would snap round to it.
var regrip: float = 0.0
const REGRIP_FROM: float = 9.0
const REGRIP_TICKS: float = 5.0
## How far ahead the blow lands, in meters: read in the wind-up and kept, so
## that one knocked away changes nothing.
var stretch: float = 0.0
var chase := ChaseStep.new()
var reel := Reel.new()
var struck := Struck.new()
var _turn: float = 0.0
## The step the move asks for, set in the wind-up and kept from then on.
var _asked: float = 0.0
## How fast the hips take it.
var _rate: float = PER_TICK
var _past: float = 0.0
## What ReachIn keeps of the blow being made.
var _kept: Dictionary = {}


## The chest the blade is aimed by, and on the move how far off it was going to
## be, so that a walk away after the blow began adds nothing.
func settled(move: Dictionary, attack_time: float, chest: Vector3) -> Vector3:
	return ReachIn.chest(_kept, move, attack_time, chest)
var _contact: Vector3 = Vector3.INF
var _clock: float = -1.0
## Which of the stand-in's feet leads, or -1 before a step.
var _front: int = -1


func reset() -> void:
	chase.reset()
	reel.kind = ""
	struck.reset()
	hips = 0.0
	feet = [0.0, 0.0]
	lifts = [0.0, 0.0]
	_turn = 0.0
	_asked = 0.0
	stretch = 0.0
	_contact = Vector3.INF
	_rate = PER_TICK
	_past = 0.0
	one_handed = false
	_clock = -1.0
	_front = -1


## What he is taking, for reel and struck: other is who strikes and body its
## stand-in.
func see(fighter: Dictionary, time: float, other: Dictionary, body: Node3D,
		rules: Dictionary) -> void:
	reel.see(fighter, time)
	struck.see(fighter, time, other, body, rules)


## move is the attack being made or {}, time its attack tick, contact where the
## blow lands in the stand-in's space or INF for none, and clock the match's tick.
func at(move: Dictionary, time: float, contact: Vector3, clock: float) -> void:
	if _clock < 0.0 or clock < _clock - 1.0:
		reset()
	var passed: float = 0.0 if _clock < 0.0 else clampf(clock - _clock, 0.0, 4.0)
	_clock = clock
	_contact = contact
	var wanted: float = 0.0
	one_handed = false
	# A strike broken off leaves no hand on its way back.
	regrip = 0.0
	if contact != Vector3.INF:
		var start: float = float(move.start) - 1.0
		# Nothing steps forward at one who is behind.
		var ahead: float = Vector2(contact.x, contact.z).length() if contact.x > 0.0 else 0.0
		# Until the first live tick the step follows the opponent, who may be run
		# up to; after it, one knocked away drags nobody after.
		if time <= start:
			stretch = ahead
			_asked = clampf(ahead - FROM, 0.0, MOST)
			if LUNGES.has(String(move.name)):
				_asked = maxf(_asked, clampf(ahead - ROOM, 0.0, DEEP))
			# A cut sent past its reach steps that much more again, over the
			# whole wind-up, so that no tick carries the body faster for it.
			_past = maxf(ahead - float(move.reach) / Units.METER, 0.0) \
					if ReachIn.CUTS.has(String(move.name)) else 0.0
			_asked = minf(_asked + _past, MOST)
			_rate = minf(PER_TICK, _asked / maxf(start - 3.0, 1.0)) if _past > 0.0 else PER_TICK
		var lead: float = start if _past > 0.0 else maxf(ceilf(_asked / PER_TICK) + 3.0, 8.0)
		if time >= start - lead and time <= start + float(move.live) + 2.0:
			wanted = _asked
		one_handed = ONE_HANDED.has(String(move.name)) and time >= start - lead \
				and time <= float(move.total) - 6.0
		var since: float = (time - float(move.total) + REGRIP_FROM) / REGRIP_TICKS
		regrip = minf(since, 1.0) if ONE_HANDED.has(String(move.name)) and since > 0.0 else 0.0
	hips = move_toward(hips, wanted, _rate * passed)
	_turn = move_toward(_turn, TURN if one_handed else 0.0, TURN_PER_TICK * passed)
	for i: int in 2:
		var goal: float = wanted if i == 0 else maxf(wanted - SPREAD, 0.0)
		var going: bool = absf(goal - feet[i]) > 0.001
		if going and lifts[i] >= RISE * 0.5:
			feet[i] = move_toward(feet[i], goal, FOOT * passed)
		lifts[i] = move_toward(lifts[i], LIFT if going else 0.0, RISE * passed)


## How far out from the stand-in's hand the model's goes along the blade, where
## beyond is what the stand-in's blade has over the model's. The stand-in draws
## its blade as long as the blow reaches, so the hand follows only as far as it
## takes to meet the body there.
func hand_out(hand: Vector3, along: Vector3, beyond: float) -> float:
	if _contact == Vector3.INF or beyond <= 0.0:
		return beyond
	var to: Vector3 = _contact - hand
	var toward: float = maxf(along.dot(to.normalized()), 0.0)
	return minf(beyond, maxf(to.length() - SWEET, -BACK) * toward)


## Moves a stand-in's joints along the step.
func into(joints: Dictionary) -> void:
	reel.into(joints)
	struck.into(joints)
	chase.into(joints)
	if _turn > 0.0:
		var trunk: Transform3D = joints.trunk
		trunk.basis = Basis(Vector3.UP, _turn) * trunk.basis
		joints.trunk = trunk
	if hips <= 0.0 and feet == [0.0, 0.0] and lifts == [0.0, 0.0]:
		_front = -1
		return
	var body := Vector3(hips, -DROP * minf(hips * 1.6, 1.0), 0.0)
	for key: String in ["hips", "trunk", "head", "sword"]:
		var at_now: Transform3D = joints[key]
		at_now.origin += body
		joints[key] = at_now
	var ankles: Array = (joints.ankles as Array).duplicate()
	var knees: Array = (joints.knees as Array).duplicate()
	var legs: Array = (joints.legs as Array).duplicate()
	if _front < 0:
		_front = 0 if (ankles[0] as Vector3).x > (ankles[1] as Vector3).x else 1
	for i: int in 2:
		var which: int = 0 if i == _front else 1
		var step := Vector3(feet[which], lifts[which], 0.0)
		ankles[i] = (ankles[i] as Vector3) + step
		legs[i] = (legs[i] as Vector3) + body
		knees[i] = (knees[i] as Vector3) + (body + step) * 0.5
	joints.off_hand = (joints.off_hand as Vector3) + body
	joints.ankles = ankles
	joints.knees = knees
	joints.legs = legs
