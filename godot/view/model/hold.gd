# While a blow holds the two still, the time the arms ease by stands still with
# them: an elbow arrives where it was at the hit and stays.
extends RefCounted

var _attack: float = -1.0
var _was: float = 0.0
var _stood: float = 0.0


## The time to ease by: now, less the ticks an attack has stood still.
func time(attacking: bool, attack_time: float, now: float) -> float:
	if attacking and is_equal_approx(attack_time, _attack) and now > _was:
		_stood += now - _was
	_attack = attack_time if attacking else -1.0
	_was = now
	return now - _stood
