# What is drawn when a hit lands: the blade or foot is where the flash is, for
# every move of every fighter's move list, however the opponent stands.
extends RefCounted

const Measure := preload("res://tests/contact_measure.gd")
const Loader := preload("res://data/loader.gd")

## The farthest the flash may be from the drawn blade or foot, in meters.
const LIMIT: float = 0.27
## And the farthest from the height the move names, on a standing opponent.
const HEIGHT_LIMIT: float = 0.4
## And on an opponent reeling or launched, whose body has already moved off.
const REELING_LIMIT: float = 0.55
## The most in one tick, as stand_suite and motion_suite have them for moves
## with no opponent to aim at.
const BLADE: float = 75.0
const HIPS: float = 0.12
## A little more than motion_suite's: at full reach the air kick's foot already
## moved this far before it stepped in, and the flying knee's hips this far.
const FOOT: float = 0.41
const KNEE_HIPS: float = 0.31


func run(t: RefCounted) -> void:
	var measure := Measure.new()
	for entry: Array in measure.moves():
		var name: String = "%s %s" % [measure.rules.fighters[entry[0]].name, entry[1]]
		var cases: Array = measure.measure(entry[0], entry[1])
		var worst: float = 0.0
		var height: float = 0.0
		var at: String = ""
		for case: Dictionary in cases:
			# What is no number counts as endlessly far, and stays.
			var placed: float = case.placed if is_finite(case.placed) else INF
			if placed > worst:
				worst = placed
				at = "%s, %s reach, live tick %d" % [case.target, case.reach, case.tick]
			if case.target == "standing":
				height = maxf(height, absf(case.height) if is_finite(case.height) else INF)
		t.ok(not cases.is_empty(), name + " can hit something")
		t.ok(worst <= LIMIT, "%s: the flash is %.2f m from the weapon (%s)" % [name, worst, at])
		t.ok(height <= HEIGHT_LIMIT, "%s: the flash is %.2f m off its height" % [name, height])
		var reeling: float = measure.reeling(entry[0], entry[1])
		print("Reeling %s: %.2f" % [name, reeling])
		t.ok(reeling <= REELING_LIMIT, "%s: the flash is %.2f m from the weapon on one reeling" % [name, reeling])
		var move: Dictionary = measure.rules.fighters[entry[0]].moves[entry[1]]
		for case: Dictionary in measure.misses(entry[0], entry[1]):
			t.ok(not case.hit, "%s is a miss by the rules (%s)" % [name, case.name])
			t.ok(case.gap > 0.0, "%s: a miss is not drawn touching (%s)" % [name, case.name])
		var kick: bool = move.kind == "kick"
		var knee: bool = kick and move.height == "mid" and move.direction == "up"
		for spot: Array in measure.corners(entry[0], entry[1]):
			var most: Dictionary = measure.speeds(entry[0], entry[1], spot[0], spot[1])
			var where: String = "%s aimed at %d, %d" % [name, spot[0], spot[1]]
			if kick:
				t.ok(most.hips <= (KNEE_HIPS if knee else HIPS), "%s: the hips move %.2f m in a tick" % [where, most.hips])
				t.ok(most.foot <= FOOT, "%s: the foot moves %.2f m in a tick" % [where, most.foot])
			else:
				t.ok(most.blade < BLADE, "%s: the blade turns %.0f degrees in a tick" % [where, most.blade])
	_heights(t)
	measure.free_bodies()


# Fighters of different heights: each is measured with bodies of its own height,
# whichever place it has in the rules. Both hit the other one in fact, as a
# blow is aimed for the height of the fighter in the other place.
func _heights(t: RefCounted) -> void:
	var usual: Array[String] = ["itsuki", "shihou"]
	var names: Array[String] = ["shihou", "itsuki"]
	var alone := Measure.new(Loader.load_rules(usual).rules)
	var mixed := Measure.new(Loader.load_rules(names).rules)
	alone.cross = true
	mixed.cross = true
	for name: String in ["First Wind", "Heel", "Air Cut"]:
		var same: Array = mixed.measure(1, name)
		var expected: Array = alone.measure(0, name)
		var off: float = 0.0
		for i: int in mini(same.size(), expected.size()):
			off = maxf(off, absf(same[i].placed - expected[i].placed))
		t.ok(same.size() == expected.size() and off < 0.001,
				"%s: Itsuki measures the same beside a shorter fighter, %.3f m off" % [name, off])
	alone.free_bodies()
	mixed.free_bodies()
