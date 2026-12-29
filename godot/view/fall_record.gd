# How each fighter went down, worked out from the states alone: the record of one
# tick comes from the record of the tick before and that tick's state, so a
# rewound or resimulated match tells it the same, and a new model is told it.
#
# A record is {} on his feet, {"none": true} for a fall that is no crumple, or a
# crumple: "left", whether he tips over his left hip; "lie", the match's tick he
# began to lie on, or -1; "rolled", whether he has rolled.
extends RefCounted

const Units := preload("res://view/units.gd")

var _by_tick: Array = [{}, {}]
var _now: Array = [{}, {}]


func clear() -> void:
	_by_tick = [{}, {}]
	_now = [{}, {}]


## Call with every state, in order.
func observe(state: Dictionary) -> void:
	var tick: int = state.tick
	for i: int in 2:
		var told: Dictionary = _by_tick[i]
		var record: Dictionary = _next(told.get(tick - 1), state.fighters[i], tick, state.view)
		told[tick] = record
		_now[i] = record


## The record of the state last observed.
func of(i: int) -> Dictionary:
	return _now[i]


# before is the record of the tick before, or null if that was never seen: then
# the state alone has to tell, and cannot tell a throw's fall from a strike's.
func _next(before: Variant, fighter: Dictionary, tick: int, view: int) -> Dictionary:
	var action: String = fighter.action
	if action in ["roll", "rise"]:
		var up: Dictionary = (before if before != null else {}).duplicate()
		if up.has("left") and action == "roll":
			up.rolled = true
		return up
	if not action in ["fall", "lie"]:
		return {}
	var age: int = fighter.action_tick
	# A knockout's lying tick stands still, so its start is kept from seeing it.
	var began: int = -1
	if action == "lie" and (int(fighter.health) > 0 or age == 0):
		began = tick - age
	if before != null and not (before as Dictionary).is_empty():
		var on: Dictionary = (before as Dictionary).duplicate()
		if on.has("left") and action == "lie" and int(on.lie) < 0:
			on.lie = tick - age
		return on
	var struck: bool
	if before != null:
		# A strike starts a fall at tick 0. A throw and a scene start it later, and
		# a launched fighter comes to lie with no fall at all.
		struck = action == "fall" and age == 0
	else:
		struck = int(fighter.rise) >= 0
	if not struck or int(fighter.y) > 0 or int(fighter.off_perch) != 0:
		return {"none": true}
	# The camera is on the side of his right: he tips over the other hip.
	var left: bool = cos(Units.radians(fighter.facing) - Units.radians(view)) > 0.0
	return {"left": left, "lie": began, "rolled": false}
