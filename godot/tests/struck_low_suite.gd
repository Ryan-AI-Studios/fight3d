# One struck while ducking is marked for the drawing and for nothing else, and
# the drawing takes its height from the state alone.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const StruckLow := preload("res://view/struck_low.gd")
const Intent := preload("res://sim/intent.gd")

const DUCK: int = Kit.D | Kit.G


func run(t: Check) -> void:
	for case: Array in [["Straight Cut", DUCK, Reactions.STAGGER, 1], ["Straight Cut", 0, Reactions.STAGGER, 0],
			["Falling Leaf", DUCK, Reactions.STAGGER, 1], ["Rising Moon", DUCK, Reactions.LAUNCHED, 1],
			["Reed Cutter", DUCK, Reactions.BLOCKSTUN, 0]]:
		_marked(t, case[0], case[1], case[2], case[3])
	_height(t)


func _struck(name: String, held: int) -> Kit:
	var k := Kit.new()
	k.place(0, -6000, 0)
	k.place(1, 6000, 0)
	k.hold(0, held, 4)
	Attacks.begin(k.fighter(0), k.fighter(1), name, true)
	for i: int in 60:
		k.hold(0, held)
		if Reactions.is_reaction(k.fighter(1).action):
			break
	return k


# Marked at the hit, kept while the reaction lasts and gone with it.
func _marked(t: Check, name: String, held: int, action: String, low: int) -> void:
	var k := _struck(name, held)
	var said: String = "%s on one %s" % [name, "ducking" if held == DUCK else "standing"]
	t.equal([k.fighter(1).action, k.fighter(1).struck_low], [action, low], said)
	var kept: Dictionary = k.state.duplicate(true)
	k.hold(0, held, 6)
	if k.fighter(1).action == action:
		t.equal(k.fighter(1).struck_low, low, said + ": kept while it lasts")
	k.hold(0, 0, 200)
	t.equal([k.fighter(1).action, k.fighter(1).struck_low], ["idle", 0], said + ": gone once he is up")
	k.state = kept
	t.equal(k.fighter(1).struck_low, low, said + ": back with a rewind")


# Low for as long as a blocked duck is held; a hit comes up over the first ticks.
func _height(t: Check) -> void:
	var fighter: Dictionary = _struck("Reed Cutter", DUCK).fighter(1)
	t.equal(StruckLow.share(fighter, 9.0), 1.0, "a block is low while the duck is held")
	fighter = _struck("Reed Cutter", DUCK).fighter(1)
	fighter.held = 0
	t.equal(StruckLow.share(fighter, 9.0), 0.0, "and not once it is let go")
	fighter = _struck("Straight Cut", DUCK).fighter(1)
	fighter.held = 0
	t.equal([StruckLow.share(fighter, 0.0), StruckLow.share(fighter, StruckLow.UP)], [1.0, 0.0],
			"a hit begins low and comes up to the reaction's own height")
	t.equal(StruckLow.share(fighter, float(fighter.stun)), 0.0, "and ends there once the duck is let go")
	fighter.held = Intent.DOWN
	t.equal(StruckLow.share(fighter, float(fighter.stun)), 1.0, "with it held he is down as the stagger ends")
	fighter = _struck("Straight Cut", 0).fighter(1)
	t.equal(StruckLow.share(fighter, 0.0), 0.0, "one struck standing is drawn as before")
