# Events tell effects and sounds what happened, so they need nothing else.
# Ids are made from the tick and order, so a replayed tick repeats its ids.
extends RefCounted

## Event ids are the tick times this, plus the order within the tick.
const PER_TICK: int = 256


## who is the attacker for contact events (hit, block, counter, launch,
## knockdown), otherwise the fighter doing it. at is [x, y, z] in units.
static func emit(events: Array, tick: int, kind: String, who: int, at: Array,
		strength: int = 0, move: String = "") -> void:
	events.append({"id": tick * PER_TICK + events.size(), "tick": tick, "kind": kind, "who": who,
			"x": at[0], "y": at[1], "z": at[2], "strength": strength, "move": move})


static func place(fighter: Dictionary) -> Array:
	return [fighter.x, fighter.y, fighter.z]
