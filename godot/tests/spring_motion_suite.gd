# The springs as drawn: something carries him until he pushes off, nothing sinks
# into the floor, and his head and hands move no faster than a body turning over
# would. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")

## The first tick of the push-off and the tick the feet are down.
const PUSHES: int = 11
const LANDS: int = 16
## What may carry him, and how far off the floor it may be, in metres.
const CARRIERS: Array[String] = ["hips", "back", "shoulder L", "shoulder R", "arm L"]
const HOVER: float = 0.03
## The kick-up's shoulders carry from this tick to the push-off, and its head
## stays clear of the floor by this much, in metres: the weight is never on it.
const SHOULDERED: int = 6
const CLEAR: float = 0.01
const SUNK: float = -0.03
## Not parts of his body.
const LOOSE: Array[String] = ["weapon", "other", "hair"]
## How far head and hands may move in a tick, in metres: over the flight, and else.
const FLYING: float = 0.4
const ELSE: float = 0.25
const FAST: Array[String] = ["Head", "LeftHand", "RightHand"]


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for way: Array in [["shihou", "itsuki", "Skyhook"], ["itsuki", "shihou", "Rising Moon"]]:
		var found: Dictionary = await spring([way[0], way[1]], way[2])
		var who: String = way[1]
		t.ok(found.ticks >= 18, "%s: seen for %d ticks" % [who, found.ticks])
		t.ok(found.hovers.is_empty(), "%s: something carries him, but %s" % [who, found.hovers])
		t.ok(found.necked.is_empty(), "%s: his shoulders carry him, not his head, but %s" % [who, found.necked])
		t.ok(found.sunk.is_empty(), "%s: nothing goes into the floor, but %s" % [who, found.sunk])
		t.ok(found.fast.is_empty(), "%s: head and hands keep their pace, but %s" % [who, found.fast])
	MatchView.models = models


## The second fighter's spring after the blow: the ticks seen, where he floats,
## sinks or moves too fast.
static func spring(names: Array, blow: String) -> Dictionary:
	var s: RefCounted = Lie.new()
	await s._open(names, 1.3)
	var game: Node = s._game
	Attacks.begin(game.session.state.fighters[0], game.session.state.fighters[1], blow, true)
	var found: Dictionary = {"ticks": 0, "hovers": [], "sunk": [], "fast": [], "necked": []}
	var last: Array[Vector3] = []
	for i: int in 320:
		var me: Dictionary = game.session.state.fighters[1]
		s._words[1] = InputWord.JUMP if me.action == Reactions.LIE and int(me.action_tick) >= 20 else 0
		await s._tick()
		me = game.session.state.fighters[1]
		if me.action != Reactions.SPRING:
			if found.ticks > 0:
				break
			# Where they lay is what the first tick of the spring comes from.
			if me.action == Reactions.LIE:
				last = _places(game.view.model(1))
			continue
		found.ticks += 1
		var tick: int = me.action_tick
		var model: Node3D = game.view.model(1)
		var low: Dictionary = Lie._lowest(model)
		for part: String in low:
			if part not in LOOSE and low[part] < SUNK:
				found.sunk.append("%s %.0f cm at %d" % [part, low[part] * 100.0, tick])
		if tick < PUSHES:
			var carried: float = INF
			for part: String in CARRIERS:
				carried = minf(carried, low.get(part, INF))
			if carried > HOVER:
				found.hovers.append("%.0f cm at %d" % [carried * 100.0, tick])
		if names[1] == "itsuki" and tick >= SHOULDERED and tick < PUSHES:
			var shoulder: float = maxf(low.get("shoulder L", INF), low.get("shoulder R", INF))
			var head: float = low.get("head", -INF)
			if shoulder > HOVER or head < CLEAR:
				found.necked.append("shoulder %.0f head %.0f cm at %d" % [shoulder * 100.0, head * 100.0, tick])
		var now: Array[Vector3] = _places(model)
		var most: float = FLYING if tick >= PUSHES and tick <= LANDS else ELSE
		for k: int in last.size():
			var step: float = now[k].distance_to(last[k])
			if step > most:
				found.fast.append("%s %.0f cm at %d" % [FAST[k], step * 100.0, tick])
		last = now
	await s._close()
	return found


static func _places(model: Node3D) -> Array[Vector3]:
	var skeleton: Skeleton3D = model.get("skeleton")
	var out: Array[Vector3] = []
	for bone: String in FAST:
		out.append(skeleton.global_transform
				* skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
	return out
