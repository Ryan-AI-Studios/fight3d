# What is drawn when a hit lands: the blade or foot is where the flash is, for
# every move of every fighter's move list, however the opponent stands.
extends RefCounted

const Measure := preload("res://tests/contact_measure.gd")

## The farthest the flash may be from the drawn blade or foot, in meters.
const LIMIT: float = 0.27
## And the farthest from the height the move names, on a standing opponent.
const HEIGHT_LIMIT: float = 0.4


func run(t: RefCounted) -> void:
	var measure := Measure.new()
	for entry: Array in measure.moves():
		var name: String = "%s %s" % [measure.rules.fighters[entry[0]].name, entry[1]]
		var cases: Array = measure.measure(entry[0], entry[1])
		var worst: float = 0.0
		var height: float = 0.0
		var at: String = ""
		for case: Dictionary in cases:
			if case.placed > worst:
				worst = case.placed
				at = "%s, %s reach, live tick %d" % [case.target, case.reach, case.tick]
			if case.target == "standing":
				height = maxf(height, absf(case.height))
		t.ok(not cases.is_empty(), name + " can hit something")
		t.ok(worst <= LIMIT, "%s: the flash is %.2f m from the weapon (%s)" % [name, worst, at])
		t.ok(height <= HEIGHT_LIMIT, "%s: the flash is %.2f m off its height" % [name, height])
	measure.free_bodies()
