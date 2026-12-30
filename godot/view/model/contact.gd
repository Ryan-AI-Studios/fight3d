# Poses him for a draw. His arms' solvers go a step at a time and lean on the
# pose before, so at the blow they are run on until they have arrived: what the
# hold then shows is where the elbow stays.
extends RefCounted

const StrikeRoll := preload("res://view/model/strike_roll.gd")

## Poses in all for the draw on which the blow arrives.
const ARRIVING: int = 4
## Ticks before the blow in which the arms are already run on, so that the last
## draw has no more left to do than any draw of the swing, and the poses then.
const LEAD: float = 2.0
const NEARING: int = 2

var _arrived: String = ""
var _time: float = 0.0


func pose(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, move: Dictionary,
		time: float, attack_time: float, chest: Vector3, floor_at: float) -> void:
	var attack: String = "" if move.is_empty() else String(fighter.get("attack", ""))
	retarget.state(fighter.action, float(fighter.action_tick), move, time, attack_time, chest)
	var turned: Dictionary = StrikeRoll.into(retarget, joints, attack, move, attack_time)
	var times: int = 1
	# Gone back in time, as a rewind does: the blow arrives again.
	if time < _time:
		_arrived = ""
	_time = time
	if attack == "" or attack_time < float(move.start) - 1.01 - LEAD:
		_arrived = ""
	elif attack_time < float(move.start) - 1.01:
		_arrived = ""
		times = NEARING
	elif attack != _arrived:
		_arrived = attack
		times = ARRIVING
	for i: int in times:
		# The posing leans and steps the joints it is given.
		retarget.apply(turned if i == times - 1 else turned.duplicate(true), floor_at)


func reset() -> void:
	_arrived = ""
