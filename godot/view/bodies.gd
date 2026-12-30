# Which stand-in and which shades each fighter has.
extends RefCounted

const StandIn := preload("res://view/stand_in.gd")
const Monkey := preload("res://view/monkey/stand_in_monkey.gd")

## The shade of each side, so that two of one fighter are told apart.
const SHADES: Dictionary = {
	"Itsuki": [Color(0.1, 0.24, 0.8), Color(0.25, 0.68, 0.9)],
	"Shihou": [Color(0.3, 0.36, 0.31), Color(0.56, 0.62, 0.52)],
}


static func shade(name: String, side: int) -> Color:
	return SHADES.get(name, SHADES["Itsuki"])[side]


## Who fights with the staff. The others fight with the blade.
static func staffed(name: String) -> bool:
	return name == "Shihou"


static func make(name: String, height: float, side: int) -> Node3D:
	var body: StandIn = Monkey.new() if staffed(name) else StandIn.new()
	body.build(height, shade(name, side))
	return body
