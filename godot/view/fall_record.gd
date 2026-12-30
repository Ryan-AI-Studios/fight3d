# How a fighter went down, read from his state for the view: see put_down in
# sim/reactions.gd.
#
# The record is {} on his feet, {"none": true} for a fall that is no crumple, or
# a crumple: "left", whether he tips over his left hip; "ticks", how long he has
# been falling and lying; "rolled", whether he has rolled; "into", how far the
# picture is from that state in ticks.
extends RefCounted

const Reactions := preload("res://sim/reactions.gd")


static func of(fighter: Dictionary, into: float = 0.0) -> Dictionary:
	var cause: int = fighter.down_by
	if cause == Reactions.NOT_DOWN or not String(fighter.action) in [Reactions.FALL,
			Reactions.LIE, Reactions.ROLL, Reactions.RISE, Reactions.SPRING]:
		return {}
	if not cause in Reactions.CRUMPLES:
		return {"none": true}
	return {"left": int(fighter.down_left) != 0, "ticks": int(fighter.down_ticks),
			"rolled": int(fighter.down_rolled) != 0, "into": into}
