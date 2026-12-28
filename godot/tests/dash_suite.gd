# Up or down: tapped it is a dash, held it circles, and either way the body moves
# at once. The dash gets out of the way of vertical attacks and not of
# horizontal ones.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")

var k := Kit.new()


func run(t: Check) -> void:
	_tap(t)
	_hold(t)
	_release(t)
	_again(t)
	_out_of_it(t)
	_verticals(t)
	_horizontals(t)


# Distance really moved on each tick after holding up for some ticks.
func _moved(held: int, ticks: int) -> Array[int]:
	k.reset()
	var moved: Array[int] = []
	for tick: int in ticks:
		var from := Vector2i(k.fighter(0).x, k.fighter(0).z)
		k.hold(Kit.U if tick < held else 0)
		var by := Vector2i(k.fighter(0).x, k.fighter(0).z) - from
		moved.append((Fx.isqrt(4 * (by.x * by.x + by.y * by.y)) + 1) >> 1)
	return moved


func _sum(values: Array[int], count: int) -> int:
	var total: int = 0
	for i: int in count:
		total += values[i]
	return total


func _tap(t: Check) -> void:
	var moved: Array[int] = _moved(1, 20)
	t.equal(k.fighter(0).action, "idle", "a dash is over after 18 ticks")
	t.ok(absi(_sum(moved, 18) - 14000) <= 10 and moved[18] == 0, "it covers 140 cm, %d" % _sum(moved, 18))
	t.ok(absi(moved[0] - 850) <= 1, "the body moves on the first tick")
	t.ok(moved.max() <= 1251, "never faster than 1250 a tick")
	t.ok(moved[1] > moved[9] and moved[9] > moved[16], "quick at first and settling at the end")
	# The step it replaces was clear of a vertical's lane on its eighth tick.
	for held: int in range(1, 9):
		moved = _moved(held, 8)
		t.ok(_sum(moved, 8) >= 6700, "let go on tick %d, clear by tick 8: %d" % [held + 1,
				_sum(moved, 8)])


func _hold(t: Check) -> void:
	var moved: Array[int] = _moved(30, 30)
	t.equal(k.fighter(0).action, "run", "held, it circles")
	for tick: int in 8:
		t.ok(absi(moved[tick] - 850) <= 1, "the same opening, tick %d" % (tick + 1))
	for tick: int in range(8, 30):
		t.ok(moved[tick] <= moved[tick - 1] + 1, "easing down, tick %d" % (tick + 1))
	t.ok(absi(moved[29] - 550) <= 1, "into 550 a tick")
	moved = _moved(10, 12)
	t.equal([k.fighter(0).action, moved[11]], ["idle", 0], "let go after deciding, it stops")


func _release(t: Check) -> void:
	for held: int in range(1, 9):
		var moved: Array[int] = _moved(held, 18)
		t.equal(k.fighter(0).action, "dash", "let go on tick %d, a dash" % (held + 1))
		t.ok(absi(_sum(moved, 18) - 14000) <= 10, "of the same length, %d" % _sum(moved, 18))
		t.ok(moved[held] > 850 or held == 8, "which speeds up at once")
	_moved(9, 10)
	t.equal(k.fighter(0).action, "idle", "after 8 ticks it is too late for a dash")


func _again(t: Check) -> void:
	for press: int in range(2, 18):
		k.reset()
		k.hold(Kit.U)
		var began: int = -1
		for tick: int in range(2, 24):
			k.hold(Kit.D if tick == press else 0)
			if began < 0 and k.fighter(0).action == "step" and k.fighter(0).action_tick == 1:
				began = tick
		var want: int = -1 if press < 9 else maxi(press, 15)
		if press >= 9 and press < 15 - int(k.rules.movement.button_buffer_ticks):
			want = -1
		t.equal(began, want, "a second dash pressed on tick %d" % press)


# Attack, Guard and Jump wait for tick 10 of a dash, and a button pressed from
# tick 4 on is still remembered then. During the opening nothing waits.
func _out_of_it(t: Check) -> void:
	for case: Array in [[InputWord.KICK, "attack"], [Kit.J, "takeoff"], [Kit.G, "guard"]]:
		for press: int in range(3, 13):
			k.reset()
			k.hold(Kit.U)
			var out: int = -1
			for tick: int in range(2, 18):
				# Guard is held, the others pressed once.
				var down: bool = tick == press or (case[0] == Kit.G and tick > press)
				k.hold(case[0] if down else 0)
				if out < 0 and k.fighter(0).action == case[1]:
					out = tick
			var want: int = maxi(press, 10)
			if case[0] != Kit.G and press < 4:
				want = -1
			t.equal(out, want, "%s pressed on tick %d of a dash" % [case[1], press])
		k.reset()
		k.hold(Kit.U, 0, 3)
		k.hold(Kit.U | case[0])
		t.equal(k.fighter(0).action, case[1], "nothing waits before the tap has become a dash")
	# Nothing protects a dash: a hit lands on it as on a step.
	var strike := Strike.new()
	var began: int = strike.begin("First Wind", 9000)
	strike.k.hold(0, Kit.U)
	strike.contact(began)
	t.ok(strike.k.events.any(func(e: Dictionary) -> bool: return e.kind == "hit" and e.who == 0),
			"a dash that is caught is a hit like any other")


# Each vertical, close and from full reach: a dash begun eight ticks before the
# hit, the latest the old step could be, gets clear.
func _verticals(t: Check) -> void:
	var tried: int = 0
	for move: Dictionary in Strike.new().moves.values():
		if move.kind != "vertical" or move.direction == "air":
			continue
		for range_name: String in ["close", "full"]:
			for side: int in [Kit.U, Kit.D]:
				tried += 1
				var hit: bool = _dashing(move.name, range_name, side, int(move.start) - 9)
				t.ok(not hit, "a dash in time gets clear of %s, %s" % [move.name, range_name])
	t.ok(tried >= 24, "vertical attacks tried")


# Whether an attack lands on a fighter who dashes this many ticks into it.
func _dashing(name: String, range_name: String, side: int, after: int) -> bool:
	var strike := Strike.new()
	var full: int = strike.edge(name, -200)
	var distance: int = {"close": 9000, "middle": (9000 + full) >> 1, "full": full}[range_name]
	var began: int = strike.begin(name, distance)
	# A follow-up waits for its parent to let it.
	while strike.k.fighter(0).attack != name:
		strike.k.hold(0)
	for i: int in maxi(after, 0):
		strike.k.hold(0)
	strike.k.hold(0, side)
	for i: int in 60:
		for event: Dictionary in strike.k.events:
			if event.tick >= began and event.who == 0 and event.kind in ["hit", "block"] \
					and event.move == name:
				return true
		strike.k.hold(0)
	return false


# Every grounded horizontal against a dash to each side begun as it begins. At
# each distance two of them catch either side, one of the two a quick one.
func _horizontals(t: Check) -> void:
	var moves: Array = Strike.new().moves.values().filter(func(m: Dictionary) -> bool:
		return m.kind == "horizontal" and m.direction != "air")
	var starts: Array = moves.map(func(m: Dictionary) -> int: return m.start)
	starts.sort()
	var quick: int = starts[(starts.size() - 1) >> 1]
	print("TABLE quick is start %d or less" % quick)
	for range_name: String in ["close", "middle", "full"]:
		for side: int in [Kit.U, Kit.D]:
			var caught: Array = []
			var fast: int = 0
			for move: Dictionary in moves:
				var hit: bool = _dashing(move.name, range_name, side, 0)
				var strike := Strike.new()
				var full: int = strike.edge(move.name, -200)
				print("TABLE %s|%s|%s|%d|%d|%d" % [move.name, range_name, "up" if side == Kit.U else "down",
						move.start, full, int(hit)])
				if hit:
					caught.append(move.name)
					fast += int(int(move.start) <= quick)
			t.ok(caught.size() >= 2 and fast >= 1, "%s, %s: caught by %s" % [range_name,
					"up" if side == Kit.U else "down", caught])
