# A launched body folds at the hips round the blow and opens without ever going
# stiff, keeps that fold whatever the one who struck him does next, and a light
# stagger has the weapon back in guard in time. The bodies need the private art.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Measure := preload("res://tests/throw_measure.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const FallRecord := preload("res://view/fall_record.gd")
const ThrowBody := preload("res://view/model/throw_body.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const Intent := preload("res://sim/intent.gd")
const Reactions := preload("res://sim/reactions.gd")
const Results := preload("res://sim/results.gd")
const Tumble := preload("res://sim/tumble.gd")

## [the one who launches, the other, his launcher, a move to hit lightly with]
const PAIRS: Array = [["shihou", "itsuki", "Root and Branch", "Lazy Swing"],
		["itsuki", "shihou", "Rising Moon", "First Wind"],
		["shihou", "itsuki", "Skyhook", "Lazy Swing"]]
## The bones of the launched body, each from his hips: how far he flies is the
# rules' business. The head is left out, as it looks at the other.
const BONES: Array[String] = ["Spine", "Chest", "UpperChest", "LeftHand", "RightHand",
		"LeftLowerArm", "RightLowerArm", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]
## How long the launched body is watched: the whole unfold and some more.
const WATCHED: int = 45
## Past the fold, the furthest a bone goes about the hips in a tick. Snapping
## open, it went 0.17 to 0.19 m and the picture flashed.
const OPENS: float = 0.13
## Ticks of the flight at which a second blow is laid on, and the furthest a bone
## may go about the hips in a tick from then. Dropping the fold at once, it went
## 0.3 to 0.45 m. The first is as early as any blow can follow a launch.
const AGAIN: Array[int] = [14, 24]
const STRUCK: float = 0.25


func run(t: Check) -> void:
	_noted(t)
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no art with a lying pose to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for pair: Array in PAIRS:
		await _launch(t, pair)
		await _stagger(t, pair)
	MatchView.models = models


# What is noted of a launch, by the states alone.
func _noted(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var state: Dictionary = Match.new_state(rules)
	var f: Array = state.fighters
	var falls := FallRecord.new()
	var look := func(tick: int, ticks: int, move: String) -> String:
		state.tick = tick
		f[1].action_tick = ticks
		f[0].attack = move
		f[0].attack_tick = 1 if move != "" else 0
		falls.see(state, rules)
		return falls.told(1, f[1], 0.0, {}).get("blow", "")
	f[1].action = "launched"
	t.equal(look.call(100, 1, "Root and Branch"), "low", "the blow that launched him")
	t.equal(look.call(102, 3, ""), "low", "kept when the other's move is cut short")
	t.equal(look.call(104, 5, "Pole Drop"), "low", "and when he begins another")
	t.equal(look.call(101, 2, ""), "low", "and when time goes back within the flight")
	f[1].action = "idle"
	t.equal(look.call(99, 9, "Root and Branch"), "", "forgotten out of the flight")
	f[1].action = "launched"
	t.equal(look.call(100, 1, "Root and Branch"), "low", "and noted again")
	f[1].air_hits = 1
	t.equal(look.call(110, 1, "Pole Drop"), "low", "kept through a blow in the air")
	t.equal(falls.told(1, f[1], 0.0, {}).get("was", {}).get("action_tick"), 1,
			"with him as he was before it")
	t.equal(look.call(90, 5, ""), "", "a time before this launch keeps nothing of it")
	f[1].air_hits = 0
	t.equal(look.call(100, 1, "Root and Branch"), "low", "noted afresh after that")
	t.equal(look.call(100, 1, "Lazy Swing"), "high", "taken from a corrected state of the same tick")
	t.equal(look.call(100, 1, ""), "mid", "and mid where that state has no attacker")
	look.call(100, 1, "Lazy Swing")
	t.equal(look.call(101, 1, "Pole Drop"), "high", "not from the move he has begun by the next tick")
	f[1].action = "idle"
	look.call(120, 1, "")
	f[1].action = "launched"
	t.equal(look.call(130, 6, "Lazy Swing"), "mid", "a start never seen is taken as mid")
	t.equal(look.call(131, 7, "Root and Branch"), "mid", "and stays so")


# The launched one's bones for each tick of the flight. after is what befalls the
# other: "perch", "struck" or nothing; again is the tick of the flight at which a
# blow in the air is laid on the launched one, or 0.
func _flight(s: RefCounted, pair: Array, after: String, again: int = 0) -> Dictionary:
	await s._open(pair.slice(0, 2), 1.4)
	var game: Node = s._game
	var f: Array = game.session.state.fighters
	Attacks.begin(f[0], f[1], pair[2], true)
	var out: Dictionary = {"bones": [], "hips": [], "states": [], "perched": false, "struck": 0}
	for i: int in 90:
		if f[1].action == "launched" and after == "perch" and f[0].attack == pair[2]:
			f[0].buffers[Attacks.KICK_BUTTON] = 2
			f[0].aimed[Attacks.KICK_BUTTON] = Intent.AWAY
		if after == "struck" and out.bones.size() == 2:
			Attacks.clear(f[0])
			f[0].action = "stagger"
			f[0].action_tick = 1
		if again > 0 and out.bones.size() >= again and int(game.session.state.freeze) == 0:
			_strike(f, game.session.rules.combat, pair[3])
			out.struck = out.bones.size()
			again = 0
		await s._tick()
		f = game.session.state.fighters
		if f[1].action != "launched":
			if not out.bones.is_empty():
				break
			continue
		out.perched = out.perched or int(f[0].perch) > 0
		if int(game.session.state.freeze) > 0 and not out.bones.is_empty():
			continue
		out.states.append(game.session.state.duplicate(true))
		out.bones.append(_bones(game))
		out.hips.append(minf(_bent(game, "Left"), _bent(game, "Right")))
		if out.bones.size() >= WATCHED:
			break
	return out


# A blow in the air, as results.gd lays one.
static func _strike(f: Array, combat: Dictionary, move: String) -> void:
	var struck: Dictionary = f[1]
	var turned: int = Tumble.at(struck)
	var kept: Dictionary = {"down_twist": Tumble.twist(struck), "down_rate": turned - Tumble.at(struck, 1),
			"down_since": struck.action_tick, "down_turn": turned, "down_was": "", "down_fell": 0,
			"reeled_by": move}
	Results._air_hit(f[0], struck, combat)
	Reactions.put_down(struck, Reactions.LAUNCH)
	struck.merge(kept, true)


static func _bones(game: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for bone: String in BONES:
		out.append(Measure.at(game, 1, bone) - Measure.at(game, 1, "Hips"))
	return out


# Degrees a thigh is out of line with the trunk.
static func _bent(game: Node, side: String) -> float:
	var trunk: Vector3 = Measure.at(game, 1, "UpperChest") - Measure.at(game, 1, "Hips")
	return rad_to_deg((-trunk).angle_to(Measure.at(game, 1, side + "LowerLeg")
			- Measure.at(game, 1, side + "UpperLeg")))


static func _steps(bones: Array) -> Array[float]:
	var out: Array[float] = []
	for k: int in range(1, bones.size()):
		out.append(Measure.far(bones[k], bones[k - 1]))
	return out


func _launch(t: Check, pair: Array) -> void:
	var name: String = pair[1]
	var s: RefCounted = Lie.new()
	var plain: Dictionary = await _flight(s, pair, "")
	t.ok(plain.bones.size() == WATCHED, "%s is launched: %d ticks seen" % [name, plain.bones.size()])
	if plain.bones.size() < WATCHED:
		s._front.queue_free()
		return
	var early: float = 0.0
	var least: float = 180.0
	for k: int in WATCHED:
		least = minf(least, plain.hips[k])
		if k < 6:
			early = maxf(early, plain.hips[k])
	t.ok(early >= 40.0, "%s folds at the hips as he is launched: %.0f degrees" % [name, early])
	t.ok(least >= 12.0, "%s is never in one line from trunk to thigh: %.0f degrees" % [name, least])
	var snap: float = 0.0
	var opening: Array[float] = _steps(plain.bones)
	for k: int in range(6, opening.size()):
		snap = maxf(snap, opening[k])
	t.ok(snap <= OPENS, "%s opens out of the fold slowly: %.3f m in a tick" % [name, snap])
	# Drawn again once time has gone back, he is as he was.
	var game: Node = s._game
	game.view.draw_between(plain.states[8], plain.states[8], 1.0)
	var back: float = minf(_bent(game, "Left"), _bent(game, "Right"))
	t.ok(absf(back - float(plain.hips[8])) <= 8.0,
			"%s drawn again after time goes back: %.0f, was %.0f" % [name, back, plain.hips[8]])
	s._front.queue_free()
	for after: String in ["struck"] + (["perch"] if pair[2] == "Root and Branch" else []):
		var other: RefCounted = Lie.new()
		var changed: Dictionary = await _flight(other, pair, after)
		if after == "perch":
			t.ok(changed.perched, "the one who struck %s does get to his perch" % name)
		var more: float = -INF
		var steps: Array[float] = _steps(plain.bones)
		var now: Array[float] = _steps(changed.bones)
		for k: int in mini(steps.size(), now.size()):
			more = maxf(more, now[k] - steps[k])
		t.ok(now.size() == steps.size() and more <= 0.02,
				"%s moves no more in a tick when the other is %s: %.3f m" % [name, after, more])
		other._front.queue_free()
	for at: int in AGAIN:
		var third: RefCounted = Lie.new()
		var hit: Dictionary = await _flight(third, pair, "", at)
		var most: float = 0.0
		var steps: Array[float] = _steps(hit.bones)
		for k: int in range(maxi(int(hit.struck) - 1, 0), steps.size()):
			most = maxf(most, steps[k])
		# The first launch's freeze is the most a sample can lag behind.
		t.ok(hit.struck >= at and hit.struck <= at + int(hit.states[0].freeze) and hit.bones.size() > int(hit.struck) + 10
				and int(hit.states[-1].fighters[1].air_hits) == 1, "%s is struck again %d ticks up" % [name, at])
		t.ok(most <= STRUCK,
				"%s struck again %d ticks up goes on from his shape: %.3f m in a tick" % [name, at, most])
		third._front.queue_free()


# A light blow: by the last tick of the stagger the weapon is as in his guard.
func _stagger(t: Check, pair: Array) -> void:
	var name: String = pair[1]
	var s: RefCounted = Lie.new()
	await s._open(pair.slice(0, 2), 1.3)
	var game: Node = s._game
	var f: Array = game.session.state.fighters
	var guard: Array = _held(game)
	Attacks.begin(f[0], f[1], pair[3], true)
	var last: Array = []
	var far: float = 0.0
	for i: int in 90:
		await s._tick()
		f = game.session.state.fighters
		if f[1].action == "stagger":
			last = _held(game)
			far = maxf(far, rad_to_deg((last[0] as Vector3).angle_to(guard[0])))
		elif not last.is_empty():
			break
	t.ok(not last.is_empty(), "%s is staggered" % name)
	if not last.is_empty():
		var off: float = rad_to_deg((last[0] as Vector3).angle_to(guard[0]))
		var apart: float = (last[1] as Vector3).distance_to(guard[1])
		t.ok(far >= 20.0 and off <= 20.0 and apart <= 0.2,
				"%s's weapon is back in guard in time: %.0f degrees, %.2f m" % [name, off, apart])
	s._front.queue_free()


# The weapon's way, and the right hand from the hips, both as his body faces.
static func _held(game: Node) -> Array:
	var model: Node3D = game.view.model(1)
	var way: Vector3 = model.global_transform.basis * ThrowBody.way_of(model.get("retarget"))
	return [way.normalized(), Measure.at(game, 1, "RightHand") - Measure.at(game, 1, "Hips")]
