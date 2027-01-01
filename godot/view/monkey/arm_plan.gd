# The staff fighter's arms through a strike, as tests/make_arm_turns.gd worked
# them out: where each palm is on the staff, how the hand is turned and which way
# the elbow goes, on every tick. Only the rear upper arm's roll is carried from
# draw to draw, in roll_arm; the rest a freeze, a rewind or a fraction of a tick
# all find the same.
extends RefCounted

const ArmTurns := preload("res://view/model/arm_turns.gd")
const TurnPlan := preload("res://view/model/turn_plan.gd")
const StrikeRoll := preload("res://view/model/strike_roll.gd")
const Moves := preload("res://view/monkey/monkey_moves.gd")
const ArmRoll := preload("res://view/monkey/arm_roll.gd")
## A row: the attack's time, then per hand its turn (x, y, z, w) and the elbow's
## way (x, y, z), both in the chest's space, and its place on the staff; last
## the hips' drop.
const WIDE: int = 18

## Strikes solved with a hand's thumb the way his guard holds it, so that it
## never goes over on the staff: while their rows are found, and as they are
## played where they have no rows. Per strike the hands held so: 0 the front
## one, 1 the rear. To add one, name it here and run make_arm_turns.gd for it.
const GUARD_GRIP: Dictionary = {"Felled Tree": [0], "Mountain Fall": [0, 1], "Root and Branch": [0],
		"Air Smash": [0], "Double Drop": [0], "Five Finger Mountain": [0]}

## Strikes whose planned elbow is still held to the range, over these attack ticks
## round the blow. The plan is made from the blow landing: missed, the hands end up
## a little elsewhere. Nowhere else, where the rule would move elbows that are right.
const RANGED: Dictionary = {"Other Way": Vector2(14.0, 18.0), "Mountain Fall": Vector2(26.0, 28.0)}

## The most the front hand turns in a tick, beyond the staff's own swing, in
## radians, where the guard's grip would have it snap round.
const SLOW_HAND: Dictionary = {"Five Finger Mountain": 0.48, "Mountain Fall": 0.5}

## Per strike: what it was worked out from, its rows, the timing it was made at.
static var TURNS: Dictionary = ArmTurns.TURNS

## For the generator: the plan is not followed.
var finding: bool = false
## The hands of the strike being solved that GUARD_GRIP holds.
var guard_hands: Array = []
## The front hand's most in a tick of the strike being solved.
var slow: float = INF
## A strike on the long staff's grip: the fists stay along the staff, the thumbs
## as they were, and a hand turns only about it.
var kept: bool = false
## Where the rear upper arm is rolled to, as ArmRoll.at gives it.
var roll := Vector2.ZERO
## The strike being made, and the rear upper arm's roll as last drawn: [it, radians].
var _name: String = ""
var _rolled: Array = []
var _time: float = 0.0
## What the last posing did, per hand: [turn, way, place].
var shown: Array = [[], []]
## The chest's turn they were recorded against.
var chest := Quaternion.IDENTITY

var _row: Array = []
var _known: Dictionary = {}


## What a strike's rows depend on besides the model.
static func key(name: String, move: Dictionary, height: float) -> String:
	# A long staff's grip moves the hands without moving what the above sees.
	var row: Dictionary = Moves.of(move)
	return (TurnPlan.key(move, height) + str(StrikeRoll.FIRST.get(name))
			+ str(StrikeRoll.ELBOWS.get(name)) + (str(row) if row.has("swung") else "")).md5_text()


## Finds the row for the attack's time, or none.
func at(name: String, attack_time: float, move: Dictionary, height: float) -> void:
	_row = []
	_name = name
	_time = attack_time
	roll = Vector2.ZERO if move.is_empty() else ArmRoll.at(name, attack_time, int(move.start))
	# Held until a row is found: rows that no longer fit leave the strike as
	# if it had none.
	guard_hands = GUARD_GRIP.get(name, [])
	slow = SLOW_HAND.get(name, INF)
	kept = not move.is_empty() and Moves.of(move).has("swung")
	if finding or move.is_empty() or not TURNS.has(name):
		return
	var named: Array = [name, height, move.hash(), TURNS[name][0]]
	var made: Array = TurnPlan.made_at(TURNS[name], move)
	if not _known.has(named):
		var timing: Dictionary = {"start": made[0], "live": made[1], "total": made[2]}
		_known[named] = key(name, move.merged(timing, true), height) == TURNS[name][0]
	if not _known[named]:
		return
	var time: float = TurnPlan.retimed(attack_time, move, made)
	var rows: Array = TURNS[name][1]
	for from: int in range(0, rows.size() - WIDE, WIDE):
		if time >= float(rows[from]) and time <= float(rows[from + WIDE]):
			var share: float = (time - float(rows[from])) / (float(rows[from + WIDE]) - float(rows[from]))
			_row = between(rows.slice(from + 1, from + WIDE), rows.slice(from + WIDE + 1, from + WIDE * 2),
					share)
			guard_hands = []
			return


## A row's numbers, without their times, this far from one to the next.
static func between(first: Array, next: Array, share: float) -> Array:
	var row: Array = []
	for i: int in 2:
		var from: int = i * 8
		var turn: Quaternion = _turn(first, from).slerp(_turn(next, from), share)
		var way: Vector3 = _way(first, from).slerp(_way(next, from), share)
		row.append_array([turn.x, turn.y, turn.z, turn.w, way.x, way.y, way.z,
				lerpf(first[from + 7], next[from + 7], share)])
	row.append(lerpf(first[16], next[16], share))
	return row


## True where the plan's elbow has the range laid over it.
func ranged() -> bool:
	var span: Vector2 = RANGED.get(_name, Vector2(1.0, 0.0))
	return _time >= span.x and _time <= span.y


## Rolls the rear upper arm after the arms are placed. passed is in ticks since
## the last draw, or below zero where there was none.
func roll_arm(rig: RefCounted, planned: bool, passed: float) -> void:
	ArmRoll.apply(rig, roll if planned else Vector2.ZERO)
	var last: float = _rolled[1] if passed >= 0.0 and not _rolled.is_empty() and _rolled[0] == _name \
			else INF
	_rolled = [_name, ArmRoll.held(rig, _name, last, passed)]


func holds() -> bool:
	return not _row.is_empty()


func drop() -> float:
	return _row[16]


## Where this hand is planned on this chest: [turn, way, place], or [] for none.
func hand(i: int, trunk: Basis) -> Array:
	if _row.is_empty():
		return []
	var from: int = i * 8
	return [Basis(trunk.get_rotation_quaternion() * _turn(_row, from)),
			trunk * _way(_row, from), float(_row[from + 7])]


static func _turn(row: Array, from: int) -> Quaternion:
	return Quaternion(row[from], row[from + 1], row[from + 2], row[from + 3]).normalized()


static func _way(row: Array, from: int) -> Vector3:
	return Vector3(row[from + 4], row[from + 5], row[from + 6]).normalized()
