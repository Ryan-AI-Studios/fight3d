# How the stand-in body is shown a projectile's or a beam's move: as a short cut,
# not as a sword that reaches as far as the shot does.
extends RefCounted

const AS_A_CUT: int = 19000


static func thrown_or_fired(move: Dictionary) -> bool:
	return move.get("kind", "") in ["projectile", "beam"]


static func for_body(move: Dictionary) -> Dictionary:
	if not thrown_or_fired(move):
		return move
	var shown: Dictionary = move.duplicate()
	shown.merge({"kind": "vertical", "reach": AS_A_CUT, "cover": 3000, "on_hit": "stagger",
			# A cut that is over in one tick would jump, and its length stays.
			"live": 3, "rest": int(move.total) - int(move.start) - 2}, true)
	return shown
