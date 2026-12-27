# Body separation, the arena edge, the view angle and latched directions.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Fx := preload("res://sim/fx.gd")
const Intent := preload("res://sim/intent.gd")
const Bodies := preload("res://sim/bodies.gd")

## Arena radius less the body radius.
const RIM: int = 86500

var k := Kit.new()


func run(t: Check) -> void:
	_separation(t)
	_edge(t)
	_both_pinned(t)
	_listing_order(t)
	_slide_order(t)
	_view(t)
	_latched(t)
	_view_keeps_its_way(t)
	_tapped_sidestep(t)


func _gap_squared() -> int:
	var a: Dictionary = k.fighter(0)
	var b: Dictionary = k.fighter(1)
	return (b.x - a.x) ** 2 + (b.z - a.z) ** 2


func _radius_squared(player: int) -> int:
	var f: Dictionary = k.fighter(player)
	return f.x * f.x + f.z * f.z


func _separation(t: Check) -> void:
	k.reset()
	k.hold(Kit.R, Kit.L, 40)
	t.equal([k.fighter(0).x, k.fighter(1).x], [-3500, 3500], "bodies stop 70 cm apart, split evenly")
	k.reset()
	k.place(0, -3500, 0)
	k.place(1, 3500, 0)
	k.hold(Kit.R)
	t.equal([k.fighter(0).x, k.fighter(1).x], [-3150, 3850], "one pushing moves both by half")


func _edge(t: Check) -> void:
	k.reset()
	k.hold(Kit.L, 0, 200)
	t.ok(_radius_squared(0) <= RIM * RIM and k.fighter(0).x < -RIM + 100, "the edge is solid")
	k.reset()
	k.place(0, -RIM, 0)
	k.place(1, -RIM + 7000, 0)
	k.hold(0, Kit.L, 10)
	t.equal(k.fighter(0).x, -RIM, "a fighter against the edge is not pushed out")
	t.equal(k.fighter(1).x, -RIM + 7000, "the free fighter gives way")


func _both_pinned(t: Check) -> void:
	k.reset()
	k.place(0, -1000, -RIM)
	k.place(1, 1000, -RIM)
	Bodies.resolve(k.fighter(0), k.fighter(1), k.rules, 2000, 0, 0)
	t.ok(_gap_squared() >= 7000 * 7000, "two pinned fighters are separated")
	for player: int in 2:
		t.ok(_radius_squared(player) <= RIM * RIM, "and stay inside, player %d" % player)
	t.equal(k.fighter(0).x, -k.fighter(1).x, "both slide the same distance")
	k.place(0, 0, RIM)
	k.place(1, 0, RIM)
	Bodies.resolve(k.fighter(0), k.fighter(1), k.rules, 100, 0, 0)
	t.ok(_gap_squared() >= 7000 * 7000, "even from the same spot")
	t.ok(k.fighter(0).x < 0 and k.fighter(1).x > 0, "they part the way they stood")


# Cases with nothing but the fighters themselves to tell which way to part.
func _listing_order(t: Check) -> void:
	# [player 1 position, player 2 position]
	for case: Array in [[[RIM, 0], [RIM - 50, 0]], [[0, 0], [0, 0]], [[0, RIM], [0, RIM]],
			[[2000, 3000], [2000, 3000]]]:
		var results: Array = []
		for swapped: bool in [false, true]:
			k.reset()
			k.place(0, case[0][0], case[0][1])
			k.place(1, case[1][0], case[1][1])
			var order: Array = [k.fighter(1), k.fighter(0)] if swapped else [k.fighter(0), k.fighter(1)]
			Bodies.resolve(order[0], order[1], k.rules, 0, 0, 0)
			results.append([k.fighter(0).x, k.fighter(0).z, k.fighter(1).x, k.fighter(1).z])
			t.ok(_gap_squared() >= 7000 * 7000, "%s ends separated" % [case])
			t.ok(_radius_squared(0) <= RIM * RIM and _radius_squared(1) <= RIM * RIM,
					"%s ends inside" % [case])
		t.equal(results[1], results[0], "%s does not depend on who is listed first" % [case])


# The slide alone, with both on one line from the center and no earlier offset.
func _slide_order(t: Check) -> void:
	var results: Array = []
	for swapped: bool in [false, true]:
		k.reset()
		k.place(0, RIM, 0)
		k.place(1, RIM - 50, 0)
		var order: Array = [k.fighter(1), k.fighter(0)] if swapped else [k.fighter(0), k.fighter(1)]
		Bodies._slide(order[0], order[1], 7000, RIM, 0, 0)
		results.append([k.fighter(0).x, k.fighter(0).z, k.fighter(1).x, k.fighter(1).z])
		t.ok(_gap_squared() >= 7000 * 7000, "the slide separates them")
	t.equal(results[1], results[0], "and does not depend on who is listed first")


func _view(t: Check) -> void:
	k.reset()
	k.place(0, -1000, -15000)
	k.place(1, 1000, 15000)
	k.hold(0)
	t.equal(absi(((k.state.view + 2048) & 4095) - 2048), 68, "the view turns 6 degrees a tick")
	k.hold(0, 0, 30)
	var line: int = Fx.angle_of(2000, 30000)
	t.ok(k.state.view == line or k.state.view == line + 2048, "and ends along the line")
	k.reset()
	k.place(0, 15000, 0)
	k.place(1, -15000, 0)
	k.hold(0, 0, 5)
	t.equal(k.state.view, 0, "fighters who have passed do not turn the view round")
	k.hold(Kit.R)
	t.equal([k.fighter(0).side, k.fighter(0).held], [-1, Intent.AWAY], "the sides have swapped")


# The line moves past a quarter turn from a still view in the middle of a step.
func _tapped_sidestep(t: Check) -> void:
	var slow := Kit.new()
	slow.rules.movement.view_turn_rate = 0
	slow.state.view = 4096 - 1000
	slow.hold(Kit.U)
	var reversed: int = 0
	for tick: int in 15:
		var before: int = slow.fighter(0).z
		slow.hold(0)
		reversed += int(slow.fighter(0).z >= before)
	t.ok(slow.fighter(0).side == -1, "the sides read differently by the end of the step")
	t.equal(reversed, 0, "a tapped step keeps going the same way")


# Fighters circling each other faster than the view can turn.
func _view_keeps_its_way(t: Check) -> void:
	k.reset()
	k.hold(Kit.R, Kit.L, 40)
	var reversals: int = 0
	var last: int = 0
	var turned: int = 0
	for tick: int in 600:
		var before: int = k.state.view
		k.hold(Kit.U | Kit.R, Kit.D | Kit.L)
		var turn: int = Fx.angle_diff(before, k.state.view)
		reversals += int(turn * last < 0)
		turned += absi(turn)
		if turn != 0:
			last = turn
	t.equal(reversals, 0, "the view never swings back")
	t.ok(turned > 4096, "through more than a whole turn")


func _latched(t: Check) -> void:
	k.reset()
	k.hold(Kit.R, 0, 20)
	k.place(0, 15000, 0)
	k.place(1, -15000, 0)
	k.hold(Kit.R, 0, 5)
	t.equal([k.fighter(0).held, k.fighter(0).action], [Intent.TOWARD, "run"],
			"a held run keeps its meaning when the sides swap")
	t.ok(k.fighter(0).vx < 0, "and still goes to the opponent")
	k.hold(Kit.R | Kit.U)
	t.equal(k.fighter(0).held, Intent.TOWARD | Intent.UP, "adding up keeps the latch")
	t.ok(k.fighter(0).vz < 0, "and up still goes into the screen")
	k.hold(0)
	k.hold(Kit.R)
	t.equal(k.fighter(0).held, Intent.AWAY, "a fresh press reads the screen again")
	# A long orbit turns the view a long way under a held direction.
	k.reset()
	var changes: int = 0
	for tick: int in 600:
		k.hold(Kit.U)
		changes += int(k.fighter(0).held != Intent.UP or k.fighter(0).side != 1)
	t.equal(changes, 0, "a held sidestep never flips")
	t.ok(k.state.view != 0, "while the view turned")
