# The close knees, asked by the kick suite: each drawn from close range as the
# blow lands, against a standing other.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Bodies := preload("res://view/bodies.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")

## Meters apart.
const APART: float = 0.9
## The height each one's knee into the middle strikes at. Shihou's plain figure
## has short legs: the finished model's knee is drawn about 0.17 m higher.
const BANDS: Dictionary = {"itsuki": [0.8, 1.2], "shihou": [0.65, 0.95]}


static func run(t: Check, lowest: float) -> void:
	var seen: int = 0
	for name: String in ["itsuki", "shihou"]:
		var names: Array[String] = [name, name]
		var k := Kit.new(names)
		var move: Dictionary = k.rules.fighters[0].moves[k.rules.fighters[0].close.K]
		var height: float = float(k.rules.fighters[0].height) / Units.METER
		var body: Node3D = Bodies.make(k.rules.fighters[0].name, height, 0)
		var fighter: Dictionary = k.fighter(0)
		fighter.action = "attack"
		fighter.attack = move.name
		var time: float = float(move.start) - 1.0
		body.call("pose", fighter, k.rules, time, time,
				{"chest": Vector3(APART, MatchView.CHEST * height, 0.0)})
		var knee: Vector3 = body.transform * (body.call("knee", 1) as Vector3)
		var other: Vector3 = body.transform * (body.call("knee", 0) as Vector3)
		print("Close knee %s: at %.2f m up, %.2f m ahead, the other knee %.2f m up" % [move.name,
				knee.y, knee.x, other.y])
		t.ok(knee.y >= BANDS[name][0] and knee.y <= BANDS[name][1], "%s strikes into the middle, %.2f m" % [move.name, knee.y])
		t.ok(other.y > lowest, "%s keeps the standing knee off the floor, %.2f m" % [move.name, other.y])
		t.ok(APART - knee.x > 0.0 and APART - knee.x < 0.35,
				"%s gets to him from %.2f m, %.2f m short" % [move.name, APART, APART - knee.x])
		seen += 1
		body.free()
	t.equal(seen, 2, "both close knees are measured")
