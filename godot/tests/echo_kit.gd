# What the Stone Echo suites share: a copy set standing, from either side. Not a
# suite.
extends "res://tests/stance_kit.gd"


## Close enough for any of his strikes, and far enough for none.
const NEAR: int = 15000
const FAR: int = 60000


func full() -> int:
	return int(k.rules.combat.energy_segment) * int(k.rules.combat.energy_segments)


func cast_now() -> void:
	hold(away() | E)


# A copy standing in front of the dummy, and Shihou free and out of the way.
func stand(distance: int = NEAR) -> void:
	apart(distance)
	me().energy = full()
	cast_now()
	run_out(40)
	k.place(who, -int(me().side) * FAR, 0)


func events(kind: String) -> Array:
	return k.events.filter(func(event: Dictionary) -> bool: return event.kind == kind)
