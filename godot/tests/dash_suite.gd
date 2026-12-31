# Up or down: tapped it is a dash, held it circles, and either way the body moves
# at once. The dash gets out of the way of vertical attacks and not of
# horizontal ones.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Fx := preload("res://sim/fx.gd")
const InputWord := preload("res://sim/input_word.gd")

## Full reach, in units from the tip of an attack: 5 cm inside it, for every
## fighter. Closer to the tip than about 4 cm, the drift of a single tick of any
## movement is enough to get out, and no player can feel so thin a band.
const FULL: int = -500

var k := Kit.new()


## Ticks the longest wait for a follow-up to begin may take.
const LONGEST_WAIT: int = 120

## Moves waited for that never began.
var _never: Array[String] = []


func run(t: Check) -> void:
	_tap(t)
	_hold(t)
	_release(t)
	_again(t)
	_out_of_it(t)
	_verticals(t)
	_horizontals(t)
	_again_and_again(t)
	t.equal(_never, [], "every move waited for begins")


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
	var moved: Array[int] = _moved(1, 19)
	t.equal(k.fighter(0).action, "idle", "a dash is over after 18 ticks")
	t.ok(absi(_sum(moved, 18) - 14000) <= 10 and moved[18] == 0, "it covers 140 cm, %d" % _sum(moved, 18))
	t.ok(absi(moved[0] - 850) <= 1, "the body moves on the first tick")
	t.ok(moved.max() <= 1251, "never faster than 1250 a tick")
	t.ok(moved[1] > moved[9] and moved[9] > moved[16], "the speed tails off")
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


# Attack, Guard and Jump wait for tick 10 of a dash. No press made before is
# lost: it comes out then. Up to the tick of release nothing waits.
func _out_of_it(t: Check) -> void:
	for case: Array in [[InputWord.KICK, "attack"], [Kit.J, "takeoff"], [Kit.G, "guard"]]:
		for press: int in range(1, 13):
			k.reset()
			var out: int = -1
			for tick: int in range(1, 18):
				# Guard is held, the others pressed once.
				var down: bool = tick == press or (case[0] == Kit.G and tick > press)
				k.hold((Kit.U if tick == 1 else 0) | (case[0] if down else 0))
				if out < 0 and k.fighter(0).action == case[1]:
					out = tick
			# The tap is let go on tick 2.
			var want: int = press if press <= 2 else maxi(press, 10)
			t.equal(out, want, "%s pressed on tick %d of a dash" % [case[1], press])
		k.reset()
		k.hold(Kit.U, 0, 3)
		k.hold(Kit.U | case[0])
		t.equal(k.fighter(0).action, case[1], "nothing waits before the tap has become a dash")
	# Several presses are settled as remembered ones always are.
	k.reset()
	k.hold(Kit.U)
	k.hold(0, 0, 2)
	k.hold(InputWord.KICK)
	k.hold(Kit.J)
	k.hold(InputWord.VERTICAL)
	k.hold(0, 0, 4)
	t.equal([k.fighter(0).action, k.fighter(0).attack], ["attack", "Heaven Splitter"],
			"Vertical beats Kick, and any attack beats Jump, aimed as the tap was")
	var seen: Array = []
	for i: int in 60:
		k.hold(0)
		var doing: String = "%s %s" % [k.fighter(0).action, k.fighter(0).attack]
		if seen.is_empty() or seen[-1] != doing:
			seen.append(doing)
	t.equal(seen, ["attack Heaven Splitter", "idle "], "and the others do not follow")
	# Nothing protects a dash: caught in one, a fighter fares as in a step.
	var fared: Array = []
	for word: int in [Kit.U, Kit.L]:
		var strike := Strike.new()
		var began: int = strike.begin("First Wind", 9000)
		strike.k.hold(0, word)
		var kind: String = strike.contact(began).get("kind", "")
		var caught: Dictionary = strike.k.fighter(1)
		fared.append([kind, caught.action, caught.health, caught.stun])
	t.equal(fared[0], fared[1], "a dash that is caught is a hit like any other")
	t.equal(fared[0][0], "hit", "and it is a hit")


# A dash begun eight ticks before the hit, the latest the old step could be,
# escapes every vertical at both ranges.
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


# The closest the move can start from: nearer than the close range a plain button
# gives its close strike instead.
func _near(strike: Strike, name: String) -> int:
	var move: Dictionary = strike.moves[name]
	if move.direction == "" and move.string == 1 and not move.has("close"):
		return int(strike.k.rules.combat.close_range)
	return 9000


# Whether an attack lands on a fighter who dashes this many ticks into it.
func _dashing(name: String, range_name: String, side: int, after: int) -> bool:
	var strike := Strike.new()
	var full: int = strike.edge(name, FULL)
	var near: int = _near(strike, name)
	var distance: int = {"close": near, "middle": (near + full) >> 1, "full": full}[range_name]
	var began: int = strike.begin(name, distance)
	# A follow-up waits for its parent to let it.
	for i: int in LONGEST_WAIT:
		if strike.k.fighter(0).attack == name:
			break
		strike.k.hold(0)
	if strike.k.fighter(0).attack != name and not _never.has(name):
		_never.append(name)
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


# A dash begun as a horizontal begins, up or down, against each of them. At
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
				var full: int = strike.edge(move.name, FULL)
				print("TABLE %s|%s|%s|%d|%d|%d" % [move.name, range_name, "up" if side == Kit.U else "down",
						move.start, full, int(hit)])
				if hit:
					caught.append(move.name)
					fast += int(int(move.start) <= quick)
			t.ok(caught.size() >= 2 and fast >= 1, "%s, %s: caught by %s" % [range_name,
					"up" if side == Kit.U else "down", caught])


# A fighter who does nothing but dash can be caught: against one who only
# repeats one horizontal, the best for the range, some of them land.
func _again_and_again(t: Check) -> void:
	var moves: Array = Strike.new().moves.values().filter(func(m: Dictionary) -> bool:
		return m.kind == "horizontal" and m.direction not in ["air", "run"] and m.string == 1)
	for range_name: String in ["close", "middle", "full"]:
		for how: Array in [[true, true], [false, true], [true, false], [false, false]]:
			var turns: bool = how[0]
			var best: Array = [0.0, "", 0, 0]
			for move: Dictionary in moves:
				var found: Array = _repeat(move.name, range_name, turns, how[1])
				var rate: float = float(found[0]) / maxi(found[1], 1)
				if rate > float(best[0]):
					best = [rate, move.name, found[0], found[1]]
			print("REPEAT %s, %s, %s: %s lands %d of %d" % [range_name,
					"changing sides" if turns else "one side",
					"range held" if how[1] else "left to drift", best[1], best[2], best[3]])
			t.ok(best[2] > 0 or not how[1], "dashing for ever is caught at %s range" % range_name)


# Plays a minute of it. Returns how many attacks hit and how many were begun.
# With held_range every attack starts from the range again; without it the two
# stay wherever the fight takes them.
func _repeat(name: String, range_name: String, turns: bool, held_range: bool) -> Array:
	var strike := Strike.new()
	var full: int = strike.edge(name, FULL)
	var near: int = _near(strike, name)
	var distance: int = {"close": near, "middle": (near + full) >> 1, "full": full}[range_name]
	var side: int = Kit.U
	var landed: int = 0
	var begun: int = 0
	for tick: int in 3600:
		var attacker: Dictionary = strike.k.fighter(0)
		var dasher: Dictionary = strike.k.fighter(1)
		var press: int = 0
		# Each attack is at a dasher who could get out of it, not one still hit.
		if tick % 2 == 0 and attacker.attack == "" and dasher.action in ["idle", "dash", "step"]:
			if held_range:
				strike.apart(distance)
			press = strike.press(name)
		var dash: int = 0
		if tick % 2 == 0 and (dasher.action == "idle" \
				or dasher.action == "dash" and int(dasher.action_tick) >= 13):
			dash = side
			if turns:
				side = Kit.D if side == Kit.U else Kit.U
		var was: Array = [attacker.attack, int(attacker.attack_tick)]
		var before: int = strike.k.events.size()
		strike.k.hold(press, dash)
		for event: Dictionary in strike.k.events.slice(before):
			landed += int(event.kind == "hit" and event.who == 0 and event.move == name)
		var now: Dictionary = strike.k.fighter(0)
		begun += int(now.attack == name and (was[0] != name or int(now.attack_tick) < was[1]))
		strike.k.fighter(1).health = 1000
		strike.k.fighter(0).health = 1000
		strike.k.state.clock = 3600
	return [landed, begun]
