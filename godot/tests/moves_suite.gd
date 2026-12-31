# Every move of the table played against a dummy: start, reach edge, height,
# block and hit advantage. Prints the measured table.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")

## The page's table: name, start, block, hit. A word where there is no number.
const PAGE: Array = [
	["First Wind", 14, -4, 6], ["Second Wind", 13, -6, 4], ["Falling Leaf", 20, -13, "heavy"],
	["Straight Cut", 17, -8, 5], ["Returning Cut", 18, -10, 7], ["Heel", 12, -3, 7],
	["Crosswind", 19, -7, 5], ["Long Thrust", 18, -11, 2], ["Gate Kick", 16, -6, "push_back"],
	["Turning Tide", 24, -9, "heavy"], ["Rising Moon", 21, -17, "launch"],
	["Back Heel", 18, -5, 9], ["Reed Cutter", 21, -14, 1], ["Root Splitter", 25, -18, "heavy"],
	["Ankle Tap", 15, -9, 1], ["Leaping Arc", 24, -5, 6], ["Heaven Splitter", 28, -7, "heavy"],
	["Flying Knee", 20, -4, 8], ["Passing Cut", 18, -8, "runs_past"],
	["Storm Lunge", 20, -12, "heavy"], ["Slide", 17, -16, "knockdown"],
]
## Air attacks: the page gives only start and damage.
const AIR: Array = [["Air Cut", 10, 40], ["Air Drop", 14, 65], ["Air Kick", 9, 35]]
## Name, live, rest, height, reach in cm, damage: the rest of the page's row.
const BODY: Dictionary = {
	"First Wind": [3, 17, "high", 175, 50], "Second Wind": [3, 19, "high", 180, 50],
	"Falling Leaf": [3, 26, "mid", 190, 85], "Straight Cut": [3, 22, "mid", 190, 75],
	"Returning Cut": [3, 24, "mid", 190, 80], "Heel": [3, 16, "high", 125, 35],
	"Crosswind": [4, 21, "mid", 185, 70], "Long Thrust": [3, 25, "mid", 245, 70],
	"Gate Kick": [3, 20, "mid", 135, 50], "Turning Tide": [4, 24, "mid", 200, 90],
	"Rising Moon": [3, 30, "mid", 165, 75], "Back Heel": [3, 20, "high", 145, 65],
	"Reed Cutter": [4, 24, "low", 180, 50], "Root Splitter": [3, 27, "low", 185, 75],
	"Ankle Tap": [3, 18, "low", 120, 30], "Leaping Arc": [4, 18, "mid", 170, 65],
	"Heaven Splitter": [4, 22, "mid", 185, 100], "Flying Knee": [5, 18, "mid", 125, 55],
	"Passing Cut": [4, 24, "mid", 210, 80], "Storm Lunge": [4, 28, "mid", 270, 95],
	"Slide": [8, 26, "low", 190, 50],
}

var s := Strike.new()
## The page being checked. Another fighter's suite puts its own here.
var page: Array = PAGE
var air: Array = AIR
var body: Dictionary = BODY


func run(t: Check) -> void:
	_rows(t)
	print("Move | start | block | hit (measured)")
	for row: Array in page:
		_move(t, row[0], row[1], row[2], row[3])
	for row: Array in air:
		_air(t, row[0], row[1], row[2])
	t.equal(s.error, "", "every move could be performed")


func _rows(t: Check) -> void:
	# The close strikes are in close_suite.gd.
	var far: Array = s.moves.values().filter(func(move: Dictionary) -> bool:
			return not move.has("close"))
	t.equal(far.size(), page.size() + air.size(), "one move per row")
	for name: String in body:
		var move: Dictionary = s.moves[name]
		var row: Array = body[name]
		t.equal([move.live, move.rest, move.height, move.reach, move.damage],
				[row[0], row[1], row[2], int(row[3]) * 100, row[4]], name + " matches the page")


func _move(t: Check, name: String, start: int, block: int, hit: Variant) -> void:
	var move: Dictionary = s.moves[name]
	var low: bool = move.height == "low"
	# Well inside reach, but not so close that bodies collide.
	var near: int = maxi(s.edge(name, -4000), 9000 + int(move.travel))
	var began: int = s.begin(name, near)
	var seen: Dictionary = s.contact(began)
	if seen.is_empty():
		t.ok(false, name + " makes no contact with a standing dummy")
		return
	var measured_start: int = int(seen.tick) - began + 1
	t.equal([measured_start, seen.kind], [start, "hit"], name + " start")
	var measured_hit: Variant = hit
	if typeof(hit) == TYPE_INT or hit in ["push_back", "runs_past", "heavy"]:
		if typeof(hit) != TYPE_INT:
			t.equal(move.on_hit, hit, name + " on hit")
		var free: Array[int] = s.free_ticks(0)
		measured_hit = free[1] - free[0]
		var wanted: int = hit if typeof(hit) == TYPE_INT else (8 if hit == "heavy" else 4)
		t.equal(measured_hit, wanted, name + " hit advantage")
	else:
		t.equal(move.on_hit, hit, name + " on hit")
		var wanted: String = "launched" if hit == "launch" else "fall"
		t.equal(s.k.fighter(1).action, wanted, name + " knocks down or launches")
	var guard: int = Kit.G | (Kit.D if low else 0)
	began = s.begin(name, near, guard)
	seen = s.contact(began, guard)
	t.equal(seen.get("kind", "nothing"), "block", name + " is blocked by the right guard")
	var held: Array[int] = s.free_ticks(guard)
	var measured_block: int = held[1] - held[0]
	t.equal(measured_block, block, name + " block advantage")
	print("%s | %d | %d | %s" % [name, measured_start, measured_block, measured_hit])
	_height(t, name, near)
	_reach(t, name)


func _height(t: Check, name: String, near: int) -> void:
	var move: Dictionary = s.moves[name]
	var wrong: int = Kit.G | (0 if move.height == "low" else Kit.D)
	var began: int = s.begin(name, near, wrong)
	var kind: String = s.contact(began, wrong).get("kind", "nothing")
	var wanted: String = {"high": "nothing", "mid": "hit", "low": "hit"}[move.height]
	t.equal(kind, wanted, "%s (%s) against the other guard" % [name, move.height])


func _reach(t: Check, name: String) -> void:
	for case: Array in [[-200, "hit"], [200, "nothing"]]:
		var began: int = s.begin(name, s.edge(name, case[0]))
		var kind: String = s.contact(began).get("kind", "nothing")
		t.equal(kind, case[1], "%s at %d units past its reach" % [name, case[0]])


func _air(t: Check, name: String, start: int, damage: int) -> void:
	var move: Dictionary = s.moves[name]
	var near: int = s.edge(name, -4000)
	var began: int = s.begin(name, near)
	var seen: Dictionary = s.contact(began)
	t.equal([int(seen.get("tick", 0)) - began + 1, 1000 - int(s.k.fighter(1).health)], [start, damage],
			name)
	t.equal(seen.get("kind", "nothing"), "hit", name + " hits a standing dummy")
	var free: Array[int] = s.free_ticks(0)
	print("%s | %d | - | %d" % [name, start, free[1] - free[0]])
	began = s.begin(name, near, Kit.G)
	t.equal(s.contact(began, Kit.G).get("kind", "nothing"), "block", name + " is blocked standing")
	for case: Array in [[-200, "hit"], [200, "nothing"]]:
		began = s.begin(name, s.edge(name, case[0]))
		t.equal(s.contact(began).get("kind", "nothing"), case[1], "%s reach %d" % [name, case[0]])
