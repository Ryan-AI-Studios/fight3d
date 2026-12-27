# Who could act first after an exchange, and by how many ticks. It reads states
# only, so it shows what the simulation did and not what the move data says.
extends RefCounted

const Actions := preload("res://sim/actions.gd")

var text: String = ""
var _waiting: bool = false
var _free: Array[int] = [-1, -1]
var _what: String = ""


## Call once for each tick with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary) -> void:
	for event: Dictionary in events:
		if event.kind == "hit" or event.kind == "block":
			_waiting = true
			_free = [-1, -1]
			_what = "%s %s" % [event.move, "blocked" if event.kind == "block" else "hit"]
	if not _waiting:
		return
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if _free[i] < 0 and Actions.is_free(fighter.action) and fighter.attack == "":
			_free[i] = state.tick
	if _free[0] >= 0 and _free[1] >= 0:
		_waiting = false
		var ahead: int = _free[1] - _free[0]
		text = "%s: player 1 %s%d, player 2 %s%d" % [_what, "+" if ahead > 0 else "", ahead,
				"+" if ahead < 0 else "", -ahead]
