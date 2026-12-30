# How a fighter went down, read from his state for the view: see put_down in
# sim/reactions.gd.
#
# The record is {} on his feet, {"none": true} for a fall that is no crumple, or
# a crumple: "left", whether he tips over his left hip; "ticks", how long he has
# been falling and lying; "rolled", whether he has rolled; "into", how far the
# picture is from that state in ticks. Either fighter of a throw that is drawn
# from tables has "throw" too: see throw_view.gd. One just launched has "blow",
# the height of what struck him.
extends RefCounted

const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")


static func of(fighter: Dictionary, into: float = 0.0, throw: Dictionary = {},
		other: Dictionary = {}, rules: Dictionary = {}) -> Dictionary:
	var record: Dictionary = _down(fighter, into)
	# Launched off the ground: how high the blow came, while the other still
	# shows which it was.
	if fighter.action == Reactions.LAUNCHED and int(fighter.air_hits) == 0 \
			and other.get("attack", "") != "":
		record.blow = Attacks.move_of(other, rules).height
	if not throw.is_empty():
		record.throw = throw
	return record


static func _down(fighter: Dictionary, into: float) -> Dictionary:
	var cause: int = fighter.down_by
	if cause == Reactions.NOT_DOWN or not String(fighter.action) in [Reactions.FALL,
			Reactions.LIE, Reactions.ROLL, Reactions.RISE, Reactions.SPRING]:
		return {}
	if not cause in Reactions.CRUMPLES:
		return {"none": true}
	return {"left": int(fighter.down_left) != 0, "ticks": int(fighter.down_ticks),
			"rolled": int(fighter.down_rolled) != 0, "into": into}
