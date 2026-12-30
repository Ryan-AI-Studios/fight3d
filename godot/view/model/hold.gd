# While a blow holds the two still, so does the picture: the attacker is not posed
# afresh, so no joint arrives late, and the time his arms ease by stands too.
extends RefCounted

const StrikeRoll := preload("res://view/model/strike_roll.gd")

var _attack: String = ""
var _at: float = -1.0
var _was: float = 0.0
var _stood: float = 0.0


## Poses him for this draw, unless it is the same moment of the same attack later.
func pose(retarget: RefCounted, joints: Dictionary, fighter: Dictionary, move: Dictionary,
		time: float, attack_time: float, chest: Vector3, floor_at: float) -> void:
	var attack: String = "" if move.is_empty() else String(fighter.get("attack", ""))
	var held: bool = attack != "" and attack == _attack and is_equal_approx(attack_time, _at) \
			and time > _was
	if held:
		_stood += time - _was
	_attack = attack
	_at = attack_time
	_was = time
	if held:
		return
	retarget.state(fighter.action, float(fighter.action_tick), move, time - _stood, attack_time, chest)
	retarget.apply(StrikeRoll.into(retarget, joints, attack, move, attack_time), floor_at)


func reset() -> void:
	_attack = ""
