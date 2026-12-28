# The versions of the jump to try against each other: the one in the movement
# data's own fields first, then those in its trial list.
extends RefCounted

var _versions: Array = []
var _at: int = 0


func _init(movement: Dictionary) -> void:
	var first: Dictionary = {"name": "A  as now"}
	for field: String in (movement.jump_trial[0] as Dictionary):
		if field != "name":
			first[field] = movement[field]
	_versions = [first] + movement.jump_trial


func name() -> String:
	return _versions[_at].name


## Puts the next version into the movement data.
func next(movement: Dictionary) -> void:
	_at = (_at + 1) % _versions.size()
	for field: String in (_versions[_at] as Dictionary):
		if field != "name":
			movement[field] = _versions[_at][field]
