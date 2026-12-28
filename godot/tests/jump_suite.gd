# The Jump button: when it starts a jump, what beats it and which way it goes.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")

var k := Kit.new()


func run(t: Check) -> void:
	_starts_at_once(t)
	_never_interrupts(t)
	_loses_to_an_attack(t)
	_goes_where_held(t)


func _starts_at_once(t: Check) -> void:
	# [what is held before, the action then]
	for case: Array in [[0, "idle"], [Kit.U, "step"], [Kit.G, "guard"], [Kit.G | Kit.D, "duck"]]:
		k.reset()
		k.hold(case[0], 0, 4)
		t.equal(k.fighter(0).action, case[1], "ready to jump")
		k.hold(case[0] | Kit.J)
		t.equal(k.fighter(0).action, "takeoff", "Jump from %s" % case[1])
	k.reset()
	k.hold(Kit.R, 0, 30)
	t.equal(k.fighter(0).action, "run", "running")
	k.hold(Kit.R | Kit.J)
	t.equal(k.fighter(0).action, "takeoff", "Jump from a run")


func _never_interrupts(t: Check) -> void:
	k.reset()
	k.hold(InputWord.HORIZONTAL)
	k.hold(0, 0, 2)
	k.hold(Kit.J)
	t.equal(k.fighter(0).action, "attack", "Jump leaves an attack alone")
	k.reset()
	k.fighter(0).action = "blockstun"
	k.fighter(0).stun = 20
	k.hold(Kit.J)
	t.equal(k.fighter(0).action, "blockstun", "and a stun")


func _loses_to_an_attack(t: Check) -> void:
	k.reset()
	k.hold(Kit.J | InputWord.KICK)
	t.equal([k.fighter(0).action, k.fighter(0).attack], ["attack", "Heel"], "an attack wins")
	k.hold(0, 0, 40)
	t.equal(k.fighter(0).action, "idle", "and no jump follows it")


func _goes_where_held(t: Check) -> void:
	var movement: Dictionary = k.rules.movement
	# [held, speed forward, speed sideways]
	for case: Array in [[0, 0, 0], [Kit.R, movement.jump_toward_speed, 0],
			[Kit.L, -int(movement.jump_away_speed), 0], [Kit.U, 0, movement.jump_away_speed],
			[Kit.D, 0, movement.jump_away_speed]]:
		k.reset()
		k.hold(Kit.J | case[0])
		k.hold(case[0], 0, 4)
		var fighter: Dictionary = k.fighter(0)
		t.equal(fighter.action, "air", "airborne")
		t.ok(absi(int(fighter.vx) - int(case[1])) <= 1 and absi(absi(int(fighter.vz)) - int(case[2])) <= 1,
				"held %d leaves the ground at %d and %d" % [case[0], fighter.vx, fighter.vz])
	t.ok(int(movement.run_side_speed) < int(movement.run_away_speed),
			"circling is now slower than backing away")
