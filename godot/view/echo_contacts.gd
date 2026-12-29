# A stone copy's blow as it is drawn: from where it stood, and with a small spark
# of its own, so that it and its owner's are not two flashes.
extends RefCounted

const Units := preload("res://view/units.gd")

## Darker and thinner than the stone the staff sheds: over the copy's pale body a
## brighter one is one flash too many.
const SPARK := Color(0.41, 0.4, 0.37, 0.5)


## Where the copy stood to strike. Cleared on the tick its blow landed, it has
## left its place with the event that says so.
static func stood(owner: Dictionary, who: int, events: Array) -> Vector3:
	for event: Dictionary in events:
		if event.kind == "echo_gone" and int(event.who) == who:
			return Units.point(event.x, 0, event.z)
	return Units.point(owner.echo_x, 0, owner.echo_z)


static func calm(result: Dictionary, kind: String) -> void:
	result.strength = 0.05
	if kind in ["counter", "launch"]:
		result.kind = "hit"
	result.calm = true
	result.color = SPARK
