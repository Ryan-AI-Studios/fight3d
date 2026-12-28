# How the body is shown a projectile's or a beam's move: as a throw from the open
# hand, never as a sword that reaches as far as the shot does.
extends RefCounted


static func thrown_or_fired(move: Dictionary) -> bool:
	return move.get("kind", "") in ["projectile", "beam"]


static func for_body(move: Dictionary) -> Dictionary:
	if not thrown_or_fired(move):
		return move
	var shown: Dictionary = move.duplicate()
	# cast names the throwing pose; the rest keeps cut-minded code from reading a
	# blow into it. throws is how far ahead a shot appears.
	shown.merge({"cast": move.kind, "kind": "vertical", "on_hit": "stagger", "throws": move.reach,
			"reach": 0, "cover": 3000}, true)
	return shown
