# Steps, runs and turning, with the numbers of the combat rules.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Fx := preload("res://sim/fx.gd")
const Intent := preload("res://sim/intent.gd")

var k := Kit.new()


func run(t: Check) -> void:
	_start(t)
	_step_toward_and_away(t)
	_sidestep(t)
	_diagonal(t)
	_run(t)
	_presses_during_a_step(t)
	_turning(t)
	_freeze(t)
	_quarter_turn(t)


func _length(player: int) -> int:
	var f: Dictionary = k.fighter(player)
	return Fx.isqrt(f.vx * f.vx + f.vz * f.vz)


func _start(t: Check) -> void:
	k.reset()
	t.equal(k.fighter(1).x - k.fighter(0).x, 30000, "fighters start 300 cm apart")
	t.equal(k.state.clock, 3600, "a round is 60 seconds")
	k.hold(0, 0, 10)
	t.equal(k.state.clock, 3590, "the clock counts down")
	t.equal(k.fighter(0).x, -15000, "no input, no movement")


func _step_toward_and_away(t: Check) -> void:
	k.reset()
	k.hold(Kit.R)
	t.equal(k.fighter(0).action, "step", "a step begins on the tick of the press")
	t.equal(k.fighter(0).x, -14300, "toward covers 70% of 10 cm on tick 1")
	k.hold(0, 0, 3)
	t.equal(k.fighter(0).x, -12270, "ticks 1 to 4 toward")
	k.hold(0, 0, 12)
	t.equal(k.fighter(0).x, -8000, "a tapped step toward covers 70 cm")
	t.equal(k.fighter(0).action_tick, 16, "a step lasts 16 ticks")
	k.hold(0)
	t.equal(k.fighter(0).action, "idle", "a released step ends")
	k.reset()
	k.hold(Kit.L)
	k.hold(0, 0, 16)
	t.equal(k.fighter(0).x, -23000, "a step away covers 80 cm")
	t.equal(k.fighter(0).z, 0, "straight along the line")
	k.reset()
	k.hold(0, Kit.L)
	t.equal(k.fighter(1).x, 14300, "for player 2, left is toward")


func _sidestep(t: Check) -> void:
	k.reset()
	var covered: int = 0
	var table: Array[int] = [1000, 1000, 1000, 900, 900, 800, 700, 700, 600, 500, 500, 400, 400,
			300, 200, 100]
	for tick: int in 16:
		var x: int = k.fighter(0).x
		var z: int = k.fighter(0).z
		k.hold(Kit.U if tick == 0 else 0)
		var square: int = (k.fighter(0).x - x) ** 2 + (k.fighter(0).z - z) ** 2
		# The distance really moved, rounded to the nearest unit.
		covered += (Fx.isqrt(4 * square) + 1) >> 1
		t.ok(absi(_length(0) - table[tick]) <= 1, "sidestep distance on tick %d" % (tick + 1))
		if tick == 0:
			t.equal([k.fighter(0).x, k.fighter(0).z], [-15000, -1000], "up is into the screen")
		if tick == 6:
			t.ok(-k.fighter(0).z < 6700, "not yet clear of a vertical after 7 ticks")
		if tick == 7:
			t.ok(-k.fighter(0).z >= 6700, "clear of a vertical after 8 ticks")
	t.equal(covered, 10000, "a sidestep covers 100 cm")
	# Round the opponent: it ends to the side and a little nearer his end.
	t.equal([k.fighter(0).x, k.fighter(0).z], [-13476, -9834], "where a sidestep ends")
	k.reset()
	k.hold(Kit.D)
	t.equal(k.fighter(0).z, 1000, "down is out of the screen")


func _diagonal(t: Check) -> void:
	k.reset()
	k.hold(Kit.U | Kit.R)
	# The average of 70% and 100%, at 45 degrees: 850 units.
	t.equal([k.fighter(0).x, k.fighter(0).z], [-15000 + 601, -601], "diagonal step, first tick")
	k.reset()
	k.hold(0, Kit.U | Kit.L)
	t.equal([k.fighter(1).x, k.fighter(1).z], [15000 - 601, -601], "diagonal step, player 2")


func _run(t: Check) -> void:
	k.reset()
	k.hold(Kit.R, 0, 16)
	t.equal(k.fighter(0).action, "step", "still a step on tick 16")
	k.hold(Kit.R)
	t.equal(k.fighter(0).action, "run", "a direction still held after tick 16 is a run")
	t.equal(k.fighter(0).x, -8000 + 867, "running toward: 5.2 m/s")
	k.hold(Kit.R)
	t.equal(k.fighter(0).x, -8000 + 1734, "running toward, second tick")
	k.hold(0)
	t.equal([k.fighter(0).action, k.fighter(0).vx], ["idle", 0], "release stops a run at once")
	k.reset()
	k.hold(Kit.L, 0, 17)
	t.equal(k.fighter(0).x, -23000 - 567, "running away: 3.4 m/s")
	k.reset()
	k.hold(Kit.U, 0, 30)
	t.ok(absi(_length(0) - 733) <= 1, "running sideways: 4.4 m/s")
	k.hold(Kit.U | Kit.R)
	t.equal(k.fighter(0).action, "run", "a run turns without a new step")
	t.ok(absi(_length(0) - 800) <= 1, "diagonal run is the average")
	k.hold(Kit.G | Kit.R)
	t.equal([k.fighter(0).action, _length(0)], ["guard", 0], "guard stops a run at once")
	k.hold(Kit.R)
	t.equal(k.fighter(0).action, "run", "held through a guard, a direction runs")


func _presses_during_a_step(t: Check) -> void:
	k.reset()
	k.hold(Kit.U)
	k.hold(Kit.U | Kit.R)
	t.equal([k.fighter(0).action_tick, k.fighter(0).move], [2, Intent.UP | Intent.TOWARD],
			"a second direction a tick later makes the step diagonal")
	k.reset()
	k.hold(Kit.R)
	k.hold(0, 0, 3)
	k.hold(Kit.R)
	t.equal(k.fighter(0).action_tick, 5, "a press on ticks 2 to 8 does not restart the step")
	k.reset()
	k.hold(Kit.R)
	k.hold(0, 0, 7)
	k.hold(Kit.R)
	t.equal([k.fighter(0).action, k.fighter(0).action_tick], ["step", 1], "from tick 9 it does")


func _turning(t: Check) -> void:
	k.reset()
	k.fighter(0).facing = 600
	k.hold(0)
	t.equal(k.fighter(0).facing, 475, "turns 11 degrees in a tick")
	k.hold(0, 0, 4)
	t.equal(k.fighter(0).facing, 0, "ends facing the opponent")
	k.reset()
	k.fighter(0).facing = 2048
	k.fighter(1).facing = 0
	k.hold(0)
	t.equal([k.fighter(0).facing, k.fighter(1).facing], [2173, 3971],
			"facing straight away, each turns the mirrored way")


func _freeze(t: Check) -> void:
	k.reset()
	k.state.freeze = 3
	k.hold(Kit.R, 0, 3)
	t.equal([k.fighter(0).x, k.fighter(0).action, k.state.clock], [-15000, "idle", 3600],
			"nothing moves during a freeze")
	t.equal(k.fighter(0).presses.size(), 1, "a press during a freeze is remembered")
	k.hold(Kit.R)
	t.equal(k.fighter(0).action, "run", "a direction held out of a freeze")


# A line that jumps exactly a quarter turn must still turn the camera to it.
func _quarter_turn(t: Check) -> void:
	for owed: int in [0, 100, -100]:
		k.reset()
		k.state.view_turn = owed
		k.place(0, 0, -15000)
		k.place(1, 0, 15000)
		k.hold(0, 0, 40)
		var left: int = absi(Fx.angle_diff(k.state.view, 1024)) % 2048
		t.ok(mini(left, 2048 - left) <= 2, "the view reaches a line a quarter turn away, owing %d" % owed)
