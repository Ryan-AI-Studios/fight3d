# Input words and the direction history that attacks will use.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const History := preload("res://sim/history.gd")
const Intent := preload("res://sim/intent.gd")

var k := Kit.new()


func run(t: Check) -> void:
	_words(t)
	_directional(t)
	_sequence(t)
	_deflect(t)
	_buttons(t)
	_after_a_crossover(t)


func _words(t: Check) -> void:
	var bits: Array[int] = [InputWord.UP, InputWord.DOWN, InputWord.LEFT, InputWord.RIGHT,
			InputWord.HORIZONTAL, InputWord.VERTICAL, InputWord.KICK, InputWord.ENERGY,
			InputWord.GUARD, InputWord.THROW, InputWord.ULTIMATE, InputWord.JUMP,
			InputWord.ALL]
	t.equal(bits, [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4095] as Array[int], "input bits")
	t.equal(InputWord.clean(1 | 2 | 8), 8, "up and down cancel")
	t.equal(InputWord.clean(4 | 8 | 1), 1, "left and right cancel")
	t.equal(InputWord.clean(4096 | 16), 16, "unknown bits are dropped")


func _directional(t: Check) -> void:
	for late: int in [8, 9]:
		k.reset()
		k.hold(Kit.D)
		k.hold(0, 0, late)
		var found: int = History.recent_direction(k.fighter(0), k.rules, k.state.tick)
		t.equal(found, Intent.DOWN if late == 8 else 0, "attack %d ticks after the press" % late)
	k.reset()
	k.hold(Kit.R, 0, 30)
	t.equal(History.recent_direction(k.fighter(0), k.rules, k.state.tick), 0,
			"a direction held through something else gives a plain attack")
	k.reset()
	k.hold(Kit.R)
	k.hold(Kit.R | Kit.U)
	t.equal(History.recent_direction(k.fighter(0), k.rules, k.state.tick),
			Intent.TOWARD | Intent.UP, "a diagonal is remembered whole")


func _sequence(t: Check) -> void:
	for gap: int in [10, 11]:
		k.reset()
		k.hold(Kit.D)
		k.hold(0, 0, gap - 1)
		k.hold(Kit.R)
		t.equal(History.down_toward(k.fighter(0), k.rules, k.state.tick), gap == 10,
				"toward %d ticks after down" % gap)
	k.reset()
	k.hold(Kit.R)
	k.hold(Kit.D)
	t.ok(not History.down_toward(k.fighter(0), k.rules, k.state.tick), "toward then down is not it")
	k.reset()
	k.hold(Kit.D)
	k.hold(Kit.D | Kit.R)
	t.ok(History.down_toward(k.fighter(0), k.rules, k.state.tick), "rolled from down to toward")


func _now() -> bool:
	return History.deflect_input(k.fighter(0), k.rules, k.state.tick)


func _deflect(t: Check) -> void:
	k.reset()
	k.hold(Kit.G)
	k.hold(Kit.G | Kit.R)
	t.ok(_now(), "toward pressed while guard is held")
	k.hold(Kit.G | Kit.R)
	t.ok(not _now(), "only on the tick of the press")
	for after: int in [0, 4, 5]:
		k.reset()
		if after == 0:
			k.hold(Kit.R | Kit.G)
		else:
			k.hold(Kit.R)
			k.hold(0, 0, after - 1)
			k.hold(Kit.G)
		t.equal(_now(), after <= 4, "guard %d ticks after toward" % after)
	k.reset()
	k.hold(Kit.G)
	k.hold(Kit.G | Kit.L)
	t.ok(not _now(), "away is not a deflect")


# The sides swap under a held key, then the other key is pressed: on screen the
# new key is toward again, and that must count as a new press.
func _after_a_crossover(t: Check) -> void:
	k.reset()
	k.hold(Kit.G | Kit.R)
	k.hold(Kit.G | Kit.R, 0, 20)
	k.place(0, 15000, 0)
	k.place(1, -15000, 0)
	k.hold(Kit.G | Kit.L)
	t.equal(k.fighter(0).held, Intent.TOWARD, "left is now toward")
	t.ok(_now(), "and pressing it completes a deflect")


func _buttons(t: Check) -> void:
	k.reset()
	# One that cannot act yet.
	k.fighter(0).action = "stagger"
	k.fighter(0).stun = 90
	k.hold(InputWord.ENERGY)
	t.equal(k.fighter(0).buffers, [0, 0, 0, 6, 0, 0], "a button is remembered")
	k.hold(InputWord.ENERGY, 0, 5)
	t.equal(k.fighter(0).buffers[3], 1, "for 6 more ticks, however long it is held")
	k.hold(InputWord.ENERGY)
	t.equal(k.fighter(0).buffers[3], 0, "then forgotten")
