# The view angle is the heading of screen right. It stays along the line between
# the fighters, turning at a limited rate, so the camera sees them side on.
extends RefCounted

const Fx := preload("res://sim/fx.gd")


## Turns state.view toward the line. state.view_turn is how far it still has to
## go: it grows as the line turns, so a view left behind keeps turning the same
## way instead of swinging back. Either end of the line may be on screen right,
## so nothing depends on which fighter is which, and fighters who pass each other
## do not turn the view: only their sides swap.
static func follow(state: Dictionary, rate: int) -> void:
	var first: Dictionary = state.fighters[0]
	var second: Dictionary = state.fighters[1]
	var line: int = Fx.angle_of(int(second.x) - int(first.x), int(second.z) - int(first.z))
	# How far the line moved since the last tick, taking whichever end is nearer.
	var moved: int = Fx.angle_diff(int(state.view) + int(state.view_turn), line)
	if moved > Fx.QUARTER_TURN:
		moved -= Fx.HALF_TURN
	elif moved < -Fx.QUARTER_TURN:
		moved += Fx.HALF_TURN
	# Exactly a quarter turn: either way is as far, so turn the way already owed.
	# The answer must not depend on the sign of moved, which a player swap flips.
	if absi(moved) == Fx.QUARTER_TURN:
		var owed: int = signi(int(state.view_turn))
		moved = Fx.QUARTER_TURN * (owed if owed != 0 else 1)
	var left: int = int(state.view_turn) + moved
	# More than half a turn behind: the other end of the line is just as good.
	if left > Fx.HALF_TURN:
		left -= Fx.HALF_TURN
	elif left < -Fx.HALF_TURN:
		left += Fx.HALF_TURN
	var step: int = clampi(left, -rate, rate)
	state.view = (int(state.view) + step) & Fx.MASK
	state.view_turn = left - step
