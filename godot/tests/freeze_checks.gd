# While a blow holds both still, no elbow or knee wanders about a still hand or
# foot, over every move of both, on the finished models.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const MatchView := preload("res://view/match_view.gd")

## The two stand this far apart, in units.
const NEAR: int = 16000
## Meters an elbow or a knee may move in a tick, and a hand or a foot that counts
## as standing still.
const WANDER: float = 0.03
const STILL: float = 0.005
## Draws after the hold that still count: the blow is let go on the first.
const AFTER: int = 1
const LIMBS: Array = [["LeftLowerArm", "LeftHand"], ["RightLowerArm", "RightHand"],
		["LeftLowerLeg", "LeftFoot"], ["RightLowerLeg", "RightFoot"]]

## Moves that do not connect from where the test stands, so are never frozen.
const UNSEEN: Dictionary = {"itsuki": ["Air Kick"], "shihou": ["Air Kick", "Scratch", "Low Swipe"]}


## These moved an elbow before their arms were planned, and still do.
const WAITING: Array[String] = ["Turning Tide", "Rising Moon", "Root Splitter", "Double Drop",
		"Tail Feint", "Stone Rhythm", "Felled Tree", "Mountain Fall"]


static func run(t: Check) -> void:
	for first: String in ["itsuki", "shihou"]:
		var names: Array[String] = [first, "shihou" if first == "itsuki" else "itsuki"]
		var strike := Strike.new(names)
		var view := MatchView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		view.build(strike.k.rules)
		var wander: Dictionary = {}
		var unseen: Array[String] = []
		var moves: Dictionary = strike.k.rules.fighters[0].moves
		for name: String in moves:
			if int(moves[name].get("scene", 0)) == 0:
				if _move(strike, view, name, wander) == 0 and not UNSEEN[first].has(name):
					unseen.append(name)
		t.ok(unseen.is_empty(), "%s: a blow froze him in each move looked at, not in: %s" % [first,
				", ".join(unseen)])
		for name: String in WAITING:
			wander.erase(name)
		t.ok(wander.is_empty(), "%s: no elbow or knee moves while a blow holds him: %s" % [first,
				", ".join(wander.keys().map(func(name: String) -> String: return "%s %s" % [name, wander[name]]))])
		view.queue_free()


# The frozen ticks seen. wander takes the worst of the move, if it is too much.
static func _move(strike: Strike, view: MatchView, name: String, wander: Dictionary) -> int:
	var model: Node3D = view.model(0)
	if strike.moves.has(name):
		strike.begin(name, NEAR)
	else:
		strike.k.reset()
		strike.apart(NEAR)
		strike.k.state.fighters[0].energy = 300
		Attacks.begin(strike.k.fighter(0), strike.k.fighter(1), name, true)
	model.reset()
	view.draw_between(strike.k.state, strike.k.state, 1.0)
	var was: Array[Vector3] = []
	var seen: int = 0
	var watched: int = 0
	var worst: float = 0.0
	var where: String = ""
	# Ticks a blow holds him do not count into total: on until the move is over.
	for tick: int in int(strike.k.rules.fighters[0].moves[name].total) + 120:
		if tick > 1 and strike.k.fighter(0).attack != name:
			break
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		view.draw_between(older, strike.k.state, 1.0)
		var fighter: Dictionary = strike.k.fighter(0)
		var rig: RefCounted = model.retarget.rig
		var now: Array[Vector3] = []
		for limb: Array in LIMBS:
			for bone: String in limb:
				now.append(model.transform * rig.at(bone))
		# The attack tick standing still is the blow holding him.
		var held: bool = int(strike.k.state.freeze) > 0
		if held:
			seen += 1
			watched = AFTER
		if fighter.attack == name and watched > 0 and not was.is_empty():
			watched -= int(not held)
			for i: int in LIMBS.size():
				var moved: float = now[i * 2].distance_to(was[i * 2])
				if now[i * 2 + 1].distance_to(was[i * 2 + 1]) < STILL and moved > maxf(worst, WANDER):
					worst = moved
					where = "%s %.0f cm" % [LIMBS[i][0], moved * 100.0]
		was = now
	if worst > 0.0:
		wander[name] = where
	return seen
