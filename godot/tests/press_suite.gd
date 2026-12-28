# Which attack a press gives, buffering, follow-ups, travel and turning.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Fx := preload("res://sim/fx.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const K: int = InputWord.KICK

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_directions(t)
	_running(t)
	_buffer_and_priority(t)
	_follow_ups(t)
	_travel(t)
	_turning(t)
	_air(t)
	_routes(t)


# Loses every queued move, as an interruption would.
class Dropping extends Strike:
	func tap(name: String, limit: int = 200) -> bool:
		var taken: bool = super.tap(name, limit)
		k.fighter(0).queued = ""
		return taken


func _attack() -> String:
	return k.fighter(0).attack


# Holds each word for its ticks, then says which move player 1 is doing.
func _after(words: Array) -> String:
	k.reset()
	for part: Array in words:
		k.hold(part[0], 0, part[1])
	return _attack()


func _directions(t: Check) -> void:
	for case: Array in [
			["First Wind", [[H, 1]]], ["Crosswind", [[Kit.R | H, 1]]], ["Turning Tide", [[Kit.L | H, 1]]],
			["Reed Cutter", [[Kit.D | H, 1]]], ["Leaping Arc", [[Kit.U | H, 1]]],
			["Root Splitter", [[Kit.D | Kit.R | V, 1]]], ["Heaven Splitter", [[Kit.U | Kit.L | V, 1]]],
			["Crosswind", [[Kit.R, 1], [0, 7], [H, 1]]], ["First Wind", [[Kit.R, 1], [0, 9], [H, 1]]],
			["Crosswind", [[Kit.R, 1], [0, 1], [H, 1]]], ["First Wind", [[Kit.R, 12], [Kit.R | H, 1]]],
			["First Wind", [[Kit.G | Kit.L, 20], [H, 1]]],
			# Toward with Guard is a Deflect; once over, its tap is forgotten.
			["First Wind", [[Kit.G | Kit.R, 40], [0, 1], [H, 1]]]]:
		t.equal(_after(case[1]), case[0], "presses %s" % [case[1]])
	k.reset()
	k.hold(Kit.U, 0, 4)
	var covered: int = k.fighter(0).z
	k.hold(Kit.U | V)
	t.equal([_attack(), k.fighter(0).action], ["Heaven Splitter", "attack"], "an attack cancels a step")
	t.ok(covered < 0 and absi(int(k.fighter(0).z) - covered) < 200, "and ground already covered is kept")
	k.reset()
	k.hold(Kit.G)
	k.hold(Kit.G | H)
	t.equal(_attack(), "First Wind", "a button pressed with Guard held attacks")


func _running(t: Check) -> void:
	for case: Array in [["Passing Cut", [[Kit.R, 20], [Kit.R | H, 1]]],
			["Storm Lunge", [[Kit.U, 20], [Kit.U | V, 1]]], ["Slide", [[Kit.R, 20], [K, 1]]],
			["Turning Tide", [[Kit.L, 20], [Kit.L | H, 1]]], ["Rising Moon", [[Kit.L, 20], [V, 1]]]]:
		t.equal(_after(case[1]), case[0], "running %s" % [case[1]])


func _buffer_and_priority(t: Check) -> void:
	t.equal(_after([[H | V | K, 1]]), "Straight Cut", "Vertical before Horizontal before Kick")
	t.equal(_after([[H | K, 1]]), "First Wind", "Horizontal before Kick")
	for early: int in [6, 7]:
		# Heel is over after tick 30: a press that many ticks before free.
		k.reset()
		k.hold(K)
		var total: int = s.moves["Heel"].total
		k.hold(0, 0, total - early - 1)
		k.hold(H)
		k.hold(0, 0, early)
		var wanted: String = "First Wind" if early <= 6 else ""
		t.equal(_attack(), wanted, "a press %d ticks early" % early)


func _follow_ups(t: Check) -> void:
	var last: int = 16
	# [ticks after the first press on which the second is made, tick the follow-up begins]
	for case: Array in [[3, last + 1], [last, last + 1], [last + 1, last + 1], [20, 20],
			[last + 10, last + 10]]:
		k.reset()
		k.hold(H)
		k.hold(0, 0, int(case[0]) - 2)
		k.hold(H)
		while _attack() != "Second Wind" and k.state.tick < 60:
			k.hold(0)
		t.equal(k.state.tick, case[1], "First Wind, follow-up pressed on tick %d" % case[0])
		t.equal([_attack(), k.fighter(0).attack_tick], ["Second Wind", 1],
				"its start counts from its own first tick")
	k.reset()
	k.hold(H)
	k.hold(0, 0, last + 9)
	k.hold(H)
	k.hold(0, 0, 40)
	t.ok(not k.events.filter(_swings).any(
			func(e: Dictionary) -> bool: return e.move == "Second Wind"),
			"pressed 11 ticks after the last live tick there is no follow-up")
	k.reset()
	k.hold(V)
	k.hold(0)
	k.hold(V)
	k.hold(0, 0, 70)
	t.equal(k.events.filter(_swings).map(func(e: Dictionary) -> String: return e.move),
			["Straight Cut", "Returning Cut"], "a string goes on after a miss")
	k.reset()
	k.hold(H)
	for i: int in 3:
		k.hold(0, 0, 6)
		k.hold(H if i == 0 else V)
	k.hold(0, 0, 90)
	t.equal(k.events.filter(_swings).map(func(e: Dictionary) -> String: return e.move),
			["First Wind", "Second Wind", "Falling Leaf"], "the whole string")


static func _swings(event: Dictionary) -> bool:
	return event.kind == "swing" and event.who == 0


func _travel(t: Check) -> void:
	for case: Array in [["First Wind", 1500], ["Crosswind", 4000], ["Turning Tide", 1000],
			["Reed Cutter", 1000], ["Leaping Arc", 6000], ["Passing Cut", 13000]]:
		var name: String = case[0]
		s.begin(name, 60000)
		# Travel began on tick 1, which begin has played.
		var origin: int = -30000
		k.hold(0, 0, int(s.moves[name].start) - 1)
		t.equal(k.fighter(0).x - origin, case[1], name + " travel before the hit")
		k.hold(0, 0, 3)
		t.equal(k.fighter(0).x - origin, case[1], name + " stops travelling once live")


func _turning(t: Check) -> void:
	for case: Array in [["First Wind", 14, 45], ["Heel", 12, 45], ["Straight Cut", 17, 0]]:
		k.reset()
		s.apart(30000)
		k.hold(s.press(case[0]))
		# Move the opponent well round and see how far the attacker turns.
		k.place(1, -15000, 30000)
		var before: int = k.fighter(0).facing
		k.hold(0)
		t.equal(Fx.angle_diff(before, k.fighter(0).facing), case[2], "%s turns per tick" % case[0])
		k.hold(0, 0, int(case[1]))
		var turned: int = Fx.angle_diff(before, k.fighter(0).facing)
		# The first third of the start is ticks 1 to start / 3, tick 1 being the first.
		@warning_ignore("integer_division")
		var ticks: int = int(case[1]) / 3 - 1
		t.equal(turned, int(case[2]) * ticks, "%s turns for a third of its start" % case[0])


func _air(t: Check) -> void:
	k.reset()
	k.hold(Kit.J)
	k.hold(H)
	k.hold(0, 0, 3)
	t.equal([k.fighter(0).action, _attack(), k.fighter(0).attack_tick], ["air", "Air Cut", 1],
			"a press on takeoff is used on the first tick in the air")
	k.hold(0, 0, 3)
	k.hold(H)
	k.hold(0, 0, 25)
	t.equal(k.events.filter(_swings).size(), 1, "one air attack per jump")
	for case: Array in [[1, 4], [20, 8]]:
		k.reset()
		k.hold(Kit.J)
		k.hold(0, 0, 3)
		k.hold(0, 0, int(case[0]))
		k.hold(V)
		var landed: int = 0
		while k.fighter(0).action != "land" and k.state.tick < 60:
			k.hold(0)
		while k.fighter(0).action == "land":
			k.hold(0)
			landed += 1
		t.equal(landed, case[1], "landing ticks with the attack on air tick %d" % case[0])


# The test helper performs a move twice in a row, and says when it cannot.
func _routes(t: Check) -> void:
	s.route(["Heel", "Heel"], 30000)
	t.equal(k.events.filter(_swings).size(), 2, "a repeated move is performed again")
	t.equal(s.error, "", "with no complaint")
	# A move that follows itself is queued while its own name is running.
	var own := Strike.new()
	own.moves["Heel"].follow = ["Heel"]
	own.route(["Heel", "Heel", "Heel"], 30000)
	t.equal([own.k.events.filter(_swings).size(), own.error], [3, ""], "each queued repeat is waited for")
	var lost := Dropping.new()
	lost.route(["First Wind", "Second Wind"], 30000)
	t.equal(lost.error, "Second Wind was dropped", "a queued move that never begins is a failure")
