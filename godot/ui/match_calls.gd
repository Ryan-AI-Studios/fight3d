# One line that says who just did what, for the things a player must read and
# may not know by sight yet. Gold is only ever a Deflect that worked.
extends RefCounted

const Look := preload("res://view/effects/look.gd")

## Ticks a line stays.
const LINGER: int = 75

var text: String = ""
var color: Color = Color.WHITE
var _left: int = 0


## Who is spoken of, "You" among them in a one-player match.
var speakers: Array = ["Player 1", "Player 2"]


## The subject and its verb.
static func say(names: Array, who: int, third: String, second: String) -> String:
	return "%s %s" % [names[who], second if names[who] == "You" else third]


## Call once for each tick with its confirmed events and the state after it.
func observe(events: Array, state: Dictionary) -> void:
	_left = maxi(_left - 1, 0)
	if _left == 0 or state.phase == "opening":
		text = ""
		_left = 0
	for event: Dictionary in events:
		var who: int = int(event.who)
		match String(event.kind):
			"throw":
				_say(say(speakers, who, "reaches", "reach") + " to throw")
			"grab":
				_say(say(speakers, who, "has", "have") + " a hold: Throw escapes")
			"escape":
				_say("The throws broke each other" if event.strength == 1
						else say(speakers, who, "escaped", "escaped") + " the throw")
			"hit":
				if event.move == "Throw":
					var other: String = speakers[1 - who]
					other = other.to_lower()
					_say("%s threw %s" % [speakers[who], other])
			"deflected":
				_tell(say(speakers, who, "deflected", "deflected"), Look.DEFLECT_GOLD)
			"deflect_failed":
				_say(say(speakers, who, "missed", "missed") + " a Deflect")


func _say(line: String) -> void:
	_tell(line, Color.WHITE)


func _tell(line: String, tint: Color) -> void:
	text = line
	color = tint
	_left = LINGER
