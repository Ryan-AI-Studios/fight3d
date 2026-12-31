# While a blow holds the match still, no joint of either body moves: neither
# the struck one's nor the striker's, hit or blocked, over every move of both,
# on the finished models. Joints are measured in the model's own space, as the
# struck one shivers: his whole model tips or shifts over where he stands
# (view/shiver.gd), which is held to its limits here, is none for the striker
# and none once the freeze is over. Cloth, hair and the tail swing by themselves.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Arms := preload("res://view/model/arms.gd")
const InputWord := preload("res://sim/input_word.gd")
const MatchView := preload("res://view/match_view.gd")
const Units := preload("res://view/units.gd")

## The two stand this far apart, in units.
const NEAR: int = 16000
## Meters a joint may move from one frozen picture to the next.
const WANDER: float = 0.001
## The most the shiver may turn a model, move its chest or a foot, or tip any
## joint under where it stood.
const TURN: float = 2.5
const CHEST_REACH: float = 0.052
## A foot on the floor stays; one lifted goes with the height it has.
const PLANTED: float = 0.15
const PLANTED_REACH: float = 0.006
const FOOT_REACH: float = 0.025
const UNDER: float = 0.011

## Frozen pictures in which a struck model was shivering.
static var _shivered: int = 0
const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head"]
const LIMBS: Array[String] = ["Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg",
		"Foot"]


static func run(t: Check) -> void:
	for first: String in ["itsuki", "shihou"]:
		var names: Array[String] = [first, "shihou" if first == "itsuki" else "itsuki"]
		var strike := Strike.new(names)
		_shivered = 0
		var view := MatchView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		view.build(strike.k.rules)
		# By what the struck one does then: the frozen ticks seen, and the faults.
		var seen: Dictionary = {}
		var faults: Dictionary = {}
		# The frozen pictures seen after hits, after blocks and in the throw.
		var kinds: Dictionary = {}
		var moves: Dictionary = strike.k.rules.fighters[0].moves
		for guard: int in [0, Kit.G]:
			for name: String in moves:
				if int(moves[name].get("scene", 0)) == 0:
					_move(strike, view, name, guard, seen, faults, kinds)
		_move(strike, view, "", 0, seen, faults, kinds)
		t.ok(kinds.size() == 3, "%s strikes: hits, blocks and the throw were seen frozen: %s"
				% [first, kinds])
		for reaction: String in seen:
			var of: Dictionary = faults.get(reaction, {})
			t.ok(of.is_empty(), "%s strikes, %s: nothing moves in %d frozen pictures: %s" % [first,
					reaction, seen[reaction], "; ".join(of.keys().map(
					func(who: String) -> String: return "%s %s" % [who, of[who]]))])
		_drawn_otherwise(t, strike, view, first)
		t.ok(not faults.has("shiver"), "%s strikes: the shiver keeps its limits: %s" % [first,
				faults.get("shiver", {})])
		t.ok(_shivered > 0, "%s strikes: the one struck was seen to shiver" % first)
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
	while at < states.size() and int(states[at].freeze) == 0:
		at += 1
	var end: int = at
	while end < states.size() and int(states[end].freeze) > 0:
		end += 1
	if at < 2 or end - at < 5 or end + 1 >= states.size():
		t.ok(false, "%s strikes: %s brings a freeze of 5 ticks or more to draw: %d to %d" % [first, name,
				at, end])
		return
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
	t.ok(worst <= WANDER, "%s strikes: a freeze looks the same however it is drawn (%.1f cm)"
			% [first, worst * 100.0])
	_ends(t, view, states, end, first)


# The end of a freeze on a screen faster than the match: the view's clock never
# falls, and no joint goes out and back.
static func _ends(t: Check, view: MatchView, states: Array, end: int, first: String) -> void:
	for i: int in range(end - 3, end):
		view.draw_between(states[i - 1], states[i], 1.0)
	var clock: RefCounted = view.get("_clock")
	var times: Array[float] = [clock.get("last")]
	var drawn: Array = [_joints(view)]
	for i: int in [end, end + 1]:
		for blend: float in [0.2, 0.5, 0.8, 1.0]:
			view.draw_between(states[i - 1], states[i], blend)
			times.append(clock.get("last"))
			drawn.append(_joints(view))
	var fell: float = 0.0
	for i: int in range(1, times.size()):
		fell = maxf(fell, times[i - 1] - times[i])
	var back: float = 0.0
	for i: int in range(1, drawn.size() - 1):
		for model: int in 2:
			for bone: String in drawn[i][model]:
				var here: Vector3 = drawn[i][model][bone]
				var before: Vector3 = drawn[i - 1][model][bone]
				back = maxf(back, here.distance_to(before)
						- (drawn[i + 1][model][bone] as Vector3).distance_to(before))
	t.ok(fell <= 0.0 and back <= 0.01,
			"%s strikes: a freeze ends forward: the clock falls %.2f, a joint goes back %.1f cm"
			% [first, fell, back * 100.0])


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
				where[bone] = model.rig.at(bone)
		out.append(where)
	return out


static func _move(strike: Strike, view: MatchView, name: String, guard: int, seen: Dictionary,
		faults: Dictionary, kinds: Dictionary) -> void:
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
	var was: Array = _joints(view)
	var shivers: Dictionary = {}
	var total: int = 0 if name == "" else int(strike.k.rules.fighters[0].moves[name].total)
	for tick: int in total + 120:
		if tick > 1 and name != "" and strike.k.fighter(0).attack != name:
			break
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, guard)
		view.draw_between(older, strike.k.state, 1.0)
		var now: Array = _joints(view)
		_shiver(view, strike.k.state, now, shivers)
		if int(strike.k.state.freeze) > 0 and int(older.freeze) > 0:
			var reaction: String = strike.k.fighter(1).action
			seen[reaction] = int(seen.get(reaction, 0)) + 1
			var kind: String = "throw" if name == "" else "block" if guard != 0 else "hit"
			kinds[kind] = int(kinds.get(kind, 0)) + 1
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
	for fault: String in shivers:
		faults.get_or_add("shiver", {})[fault] = "in %s" % (name if name != "" else "Throw")


# What the shiver does to where each model stands, against its stand-in's place.
static func _shiver(view: MatchView, state: Dictionary, joints: Array, faults: Dictionary) -> void:
	for i: int in 2:
		var model: Node3D = view.model(i)
		var place: Transform3D = (view.body(i) as Node3D).transform
		var shaken: Transform3D = model.get("shaken")
		if not model.transform.is_equal_approx(shaken * place):
			faults["%d stands elsewhere than it should" % i] = true
		var still: bool = shaken.is_equal_approx(Transform3D.IDENTITY)
		if int(state.freeze) == 0 and not still:
			faults["%d shivers after the freeze" % i] = true
		if i == 0 and not still:
			faults["the striker shivers"] = true
		_shivered += 1 if i == 1 and not still else 0
		if shaken.basis.get_rotation_quaternion().get_angle() > deg_to_rad(TURN):
			faults["%d turns too far" % i] = true
		var height: float = float(view.get("_rules").fighters[i].height) / Units.METER
		var chest: Vector3 = place.origin + Vector3.UP * MatchView.CHEST * height
		if (shaken * chest).distance_to(chest) > CHEST_REACH:
			faults["%d's chest goes too far" % i] = true
		for bone: String in joints[i]:
			var at: Vector3 = place * (joints[i][bone] as Vector3)
			if bone.ends_with("Foot") and (shaken * at).distance_to(at) > \
					(PLANTED_REACH if at.y < PLANTED else FOOT_REACH):
				faults["%d's foot goes too far" % i] = true
			if (shaken * at).y < minf(at.y, 0.0) - UNDER:
				faults["%d goes under the floor" % i] = true
