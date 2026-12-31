# How a fighter went down, read from his state for the view: see put_down in
# sim/reactions.gd.
#
# The record is {} on his feet, {"none": true} for a fall that is no crumple, or
# a crumple: "left", whether he tips over his left hip; "ticks", how long he has
# been falling and lying; "rolled", whether he has rolled; "into", how far the
# picture is from that state in ticks. Either fighter of a throw that is drawn
# from tables has "throw" too: see throw_view.gd. One just launched has "blow",
# the height of what struck him: the state loses it when the other moves on, so
# match_view's instance keeps it until he is out of that flight. Struck again in
# the air he has "was" too, the fighter as the states last had him before that.
extends RefCounted

const Reactions := preload("res://sim/reactions.gd")
const Attacks := preload("res://sim/attacks.gd")
## Per fighter: [the tick his launch was first seen, the blow's height, the
## fighter before any blow in the air], or [].
var _launches: Array[Array] = [[], []]


## Notes how high the blow came that launched either one off the ground, on the
## tick it landed. Call with every state, in order. A launch whose start was not
## seen is taken as "mid" from then on.
func see(state: Dictionary, rules: Dictionary) -> void:
	for i: int in 2:
		var fighter: Dictionary = state.fighters[i]
		if fighter.action != Reactions.LAUNCHED:
			_launches[i] = []
			continue
		# Time gone back to before this launch: what is noted is a later one.
		if not _launches[i].is_empty() and int(state.tick) < int(_launches[i][0]):
			_launches[i] = []
		if int(fighter.air_hits) != 0:
			continue
		# Noted again on the very tick it was noted: a corrected state of that tick
		# may have launched him with another. A tick later the other may already
		# have begun his next move.
		if _launches[i].is_empty() or int(state.tick) == int(_launches[i][0]) \
				and int(fighter.action_tick) <= 1 and state.fighters[1 - i].attack != "":
			var other: Dictionary = state.fighters[1 - i]
			var landed: bool = int(fighter.action_tick) <= 1 and other.attack != ""
			_launches[i] = [state.tick, Attacks.move_of(other, rules).height if landed else "mid", {}]
		_launches[i][2] = fighter.duplicate(true)


## Fighter i's record, with the blow that launched him if he is in that flight.
func told(i: int, fighter: Dictionary, into: float, throw: Dictionary) -> Dictionary:
	var kept: Array = _launches[i]
	var record: Dictionary = of(fighter, into, throw, "" if kept.is_empty() else String(kept[1]))
	if record.has("blow") and int(fighter.air_hits) > 0:
		record.was = kept[2]
	return record


static func of(fighter: Dictionary, into: float = 0.0, throw: Dictionary = {},
		blow: String = "") -> Dictionary:
	var record: Dictionary = _down(fighter, into)
	if fighter.action == Reactions.LAUNCHED and blow != "":
		record.blow = blow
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
