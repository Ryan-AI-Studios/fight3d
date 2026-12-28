# One line that says who just did what, for the things a player must read and
# may not know by sight yet. Gold is only ever a Deflect that worked.
extends RefCounted

const Look := preload("res://view/effects/look.gd")

## Ticks a line stays.
const LINGER: int = 75

var text: String = ""
var color: Color = Color.WHITE
var _left: int = 0


## Call once for each tick with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary) -> void:
	_left = maxi(_left - 1, 0)
	if _left == 0 or state.phase == "opening":
		text = ""
		_left = 0
	for event: Dictionary in events:
		var who: int = int(event.who) + 1
		match String(event.kind):
			"throw":
				_say("Player %d reaches to throw" % who)
			"grab":
				_say("Player %d has a hold: press Throw to escape" % who)
			"escape":
				_say("The throws broke each other" if event.strength == 1
						else "Player %d escaped the throw" % who)
			"hit":
				if event.move == "Throw":
					_say("Player %d threw player %d" % [who, 3 - who])
			"deflected":
				_say("Player %d deflected" % who, Look.DEFLECT_GOLD)
			"deflect_failed":
				_say("Player %d missed a Deflect" % who)


func _say(line: String, tint: Color = Color.WHITE) -> void:
	text = line
	color = tint
	_left = LINGER
