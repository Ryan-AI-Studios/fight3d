# While a blow holds the match still, no joint of either body moves: neither
# the struck one's nor the striker's, hit or blocked, over every move of both,
# on the finished models. Cloth, hair and the tail swing by themselves.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Arms := preload("res://view/model/arms.gd")
const InputWord := preload("res://sim/input_word.gd")
const MatchView := preload("res://view/match_view.gd")

## The two stand this far apart, in units.
const NEAR: int = 16000
## Meters a joint may move from one frozen picture to the next.
const WANDER: float = 0.001
const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
const LIMBS: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg",
		"Foot"]


static func run(t: Check) -> void:
	for first: String in ["itsuki", "shihou"]:
		var names: Array[String] = [first, "shihou" if first == "itsuki" else "itsuki"]
		var strike := Strike.new(names)
		var view := MatchView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		view.build(strike.k.rules)
		# By what the struck one does then: the frozen ticks seen, and the faults.
		var seen: Dictionary = {}
		var faults: Dictionary = {}
		var moves: Dictionary = strike.k.rules.fighters[0].moves
		for guard: int in [0, Kit.G]:
			for name: String in moves:
				if int(moves[name].get("scene", 0)) == 0:
					_move(strike, view, name, guard, seen, faults)
		_move(strike, view, "", 0, seen, faults)
		for reaction: String in seen:
			var of: Dictionary = faults.get(reaction, {})
			t.ok(of.is_empty(), "%s strikes, %s: nothing moves in %d frozen pictures: %s" % [first,
					reaction, seen[reaction], "; ".join(of.keys().map(
					func(who: String) -> String: return "%s %s" % [who, of[who]]))])
		_drawn_otherwise(t, strike, view, first)
		view.queue_free()


# A heavy blow's freeze drawn as a faster screen, a pause or a rewind inside it
# would draw it: each picture is the one drawn tick by tick.
static func _drawn_otherwise(t: Check, strike: Strike, view: MatchView, first: String) -> void:
	var name: String = "Heaven Splitter" if first == "itsuki" else "Felled Tree"
	if strike.moves.has(name):
		strike.begin(name, NEAR, 0)
	else:
		strike.k.reset()
		strike.apart(NEAR)
		Attacks.begin(strike.k.fighter(0), strike.k.fighter(1), name, true)
	var states: Array = [strike.k.state.duplicate(true)]
	for tick: int in 80:
		strike.k.hold(0, 0)
		states.append(strike.k.state.duplicate(true))
	var at: int = 0
	while at < states.size() - 1 and int(states[at].freeze) == 0:
		at += 1
	for model: int in 2:
		view.model(model).reset()
	var plain: Array = []
	for i: int in at + 5:
		view.draw_between(states[maxi(i - 1, 0)], states[i], 1.0)
		plain.append(_joints(view))
	var worst: float = 0.0
	for model: int in 2:
		view.model(model).reset()
	view.draw_between(states[0], states[0], 1.0)
	for i: int in range(1, at):
		view.draw_between(states[i - 1], states[i], 1.0)
	# The first frozen picture part of the way, then held as by a pause.
	for blend: float in [0.3, 0.6, 1.0, 0.1]:
		view.draw_between(states[at - 1], states[at], blend)
		worst = maxf(worst, _off(_joints(view), plain[at]))
	# On, back one tick inside the freeze, and on again.
	for i: int in [at + 1, at + 2, at + 3, at + 2, at + 4]:
		view.draw_between(states[i - 1], states[i], 0.5)
		worst = maxf(worst, _off(_joints(view), plain[i]))
	t.ok(at > 1 and worst <= WANDER, "%s strikes: a freeze looks the same however it is drawn (%.1f cm)"
			% [first, worst * 100.0])


static func _off(a: Array, b: Array) -> float:
	var most: float = 0.0
	for i: int in 2:
		for bone: String in a[i]:
			most = maxf(most, (a[i][bone] as Vector3).distance_to(b[i][bone]))
	return most


static func _joints(view: MatchView) -> Array:
	var out: Array = []
	for i: int in 2:
		var model: Node3D = view.model(i)
		var skeleton: Skeleton3D = model.skeleton
		var names: Array[String] = TRUNK.duplicate()
		for side: String in ["Left", "Right"]:
			for part: String in LIMBS:
				names.append(side + part)
			for finger: String in Arms.FINGERS:
				names.append(side + finger)
		var where: Dictionary = {}
		for bone: String in names:
			var id: int = skeleton.find_bone(bone)
			if id >= 0:
				where[bone] = model.transform * (model.rig.at(bone) as Vector3)
		out.append(where)
	return out


static func _move(strike: Strike, view: MatchView, name: String, guard: int, seen: Dictionary,
		faults: Dictionary) -> void:
	if name == "":
		# A throw, from within reach.
		strike.k.reset()
		strike.apart(NEAR / 2)
		strike.k.hold(InputWord.THROW)
	elif strike.moves.has(name):
		strike.begin(name, NEAR, guard)
	else:
		strike.k.reset()
		strike.apart(NEAR)
		strike.k.state.fighters[0].energy = 300
		Attacks.begin(strike.k.fighter(0), strike.k.fighter(1), name, true)
	for i: int in 2:
		view.model(i).reset()
	view.draw_between(strike.k.state, strike.k.state, 1.0)
	var was: Array = []
	var total: int = 0 if name == "" else int(strike.k.rules.fighters[0].moves[name].total)
	for tick: int in total + 120:
		if tick > 1 and name != "" and strike.k.fighter(0).attack != name:
			break
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, guard)
		view.draw_between(older, strike.k.state, 1.0)
		var now: Array = _joints(view)
		if int(strike.k.state.freeze) > 0 and int(older.freeze) > 0:
			var reaction: String = strike.k.fighter(1).action
			seen[reaction] = int(seen.get(reaction, 0)) + 1
			for i: int in 2:
				var who: String = ["striker", "struck"][i]
				for bone: String in now[i]:
					var moved: float = (now[i][bone] as Vector3).distance_to(was[i][bone])
					if moved <= WANDER:
						continue
					var of: Dictionary = faults.get_or_add(reaction, {})
					# The worst joint of each, and the move it was in.
					var worst: String = of.get(who, "")
					if worst == "" or moved * 100.0 > float(worst.get_slice(" ", 1)):
						of[who] = "%s %.1f cm in %s" % [bone, moved * 100.0, name if name != "" else "Throw"]
		was = now
