# The one number per fighter for "Energy is active now", from 0 to 1. The
# finished model's glow and outline follow it.
extends RefCounted

const RISE: float = 8.0
const FALL: float = 12.0


## move is the attack being made, or {}; time is its tick.
static func amount(move: Dictionary, time: float) -> float:
	if move.is_empty() or (int(move.get("energy", 0)) == 0 and int(move.get("ultimate", 0)) == 0):
		return 0.0
	return clampf(minf(time / RISE, (float(move.total) - time) / FALL), 0.0, 1.0)
