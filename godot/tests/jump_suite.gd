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
	_lands_to_the_side(t)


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


# A whole jump to one side covers that speed for all its time in the air, the
# other way for up and for down, and the same for either player.
func _lands_to_the_side(t: Check) -> void:
	var ticks: int = k.rules.movement.air_ticks
	var far: int = ticks * int(k.rules.movement.jump_away_speed)
	for slot: int in 2:
		var ends: Array[Vector2] = []
		for side: int in [Kit.U, Kit.D]:
			k.reset()
			k.place(0, -30000, 0)
			k.place(1, 30000, 0)
			var from := Vector2(k.fighter(slot).x, k.fighter(slot).z)
			var words: Array = [0, 0]
			words[slot] = Kit.J | side
			k.hold(words[0], words[1])
			words[slot] = side
			for i: int in ticks + 6:
				if k.fighter(slot).action == "land":
					break
				k.hold(words[0], words[1])
			t.equal(k.fighter(slot).action, "land", "it lands")
			ends.append(Vector2(k.fighter(slot).x, k.fighter(slot).z) - from)
		t.ok(absf(absf(ends[0].y) - far) < 200.0 and absf(ends[0].y + ends[1].y) < 100.0,
				"player %d lands %d and %d to the sides" % [slot + 1, ends[0].y, ends[1].y])
