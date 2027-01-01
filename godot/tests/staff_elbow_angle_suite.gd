# The staff fighter's elbows on every tick of every planned strike, landed and
# missed, by two rules. The angle the elbow stands at about the line from shoulder
# to hand must be one an arm gets to: the range in elbow_range_suite lets go with
# the hand above the shoulder, and an elbow turned the wrong way round passed it
# there. And with the hand below the shoulder neither hand, nor the front arm's
# elbow, is behind the plane of his back, whatever the angle reads. Needs the art.
extends RefCounted

const Bend := preload("res://view/model/sword_elbow.gd")
const ArmTurns := preload("res://view/model/arm_turns.gd")
const ArmDraws := preload("res://tests/arm_draws.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Art := preload("res://view/model/art.gd")

## Where the two read today, to be taken off as each is put right.
const Named := preload("res://tests/staff_elbow_named.gd")

## The other this far off is hit, is never touched, or is chest to chest, as near
## as the rules let two bodies stand. Under 1000 the harness parts them the wrong
## way round and he strikes with the other behind him.
const HIT: int = 16000
const AWAY: int = 80000
const CLOSE: int = 7000
## An elbow this far past the angle an arm gets to, in degrees, is at fault.
const GOOD: float = 15.0
## His back stands this far behind the shoulder joint, in metres.
const BACK: float = 0.09


func run(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art here, so no elbows to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var found: Array = [{}, {}]
	for name: String in ArmTurns.TURNS:
		for far: int in [HIT, AWAY]:
			# A blow timed off another that has to meet never comes out of a miss.
			var openers: Array = strike.k.rules.fighters[0].moves.keys().filter(
					func(other: String) -> bool: return String(strike.k.rules.fighters[0].moves[other].get(
							"rhythm", "")) == name)
			if far == AWAY and not openers.is_empty():
				_missed(t, strike, name, openers[0])
			else:
				t.ok(measure(view, strike, name, far, found), "%s was measured %d off" % [name, far])
	# Chest to chest, where a thrust has the least room.
	t.ok(measure(view, strike, "Stone Poke", CLOSE, found), "Stone Poke was played out close")
	_held(t, found[0], Named.PAST, GOOD, "degrees past")
	_held(t, found[1], Named.BEHIND, BACK * 100.0, "cm behind his back")
	view.queue_free()
	MatchView.models = models


# The second button is pressed on a miss from where it brings the blow out of a
# hit, and on past the opener's live ticks, and the blow never begins.
static func _missed(t: RefCounted, strike: RefCounted, name: String, opener: String) -> void:
	var move: Dictionary = strike.k.rules.fighters[0].moves[opener]
	var over: int = int(move.start) + int(move.live)
	# The attack tick of the opener on which a landed blow is answered.
	var pressed: int = -1
	for draw: Array in ArmDraws.of(strike, name, HIT):
		if draw[4] == name:
			break
		pressed = int(draw[2])
	var lands: Array = ArmDraws.of(strike, name, HIT, pressed)
	t.ok(lands.any(func(draw: Array) -> bool: return draw[4] == name),
			"%s comes out of a hit with that press, from tick %d" % [name, pressed])
	var through: bool = false
	var came: bool = false
	for draw: Array in ArmDraws.of(strike, name, AWAY, pressed):
		through = through or draw[4] == opener and int(draw[2]) >= over
		came = came or draw[4] == name
	t.ok(through, "%s was seen through its miss" % opener)
	t.ok(not came, "%s never came out of it" % name)


static func _held(t: RefCounted, found: Dictionary, named: Dictionary, good: float,
		what: String) -> void:
	for key: String in found:
		var worst: Dictionary = {}
		var fault: String = ""
		for tick: int in found[key]:
			var most: float = good
			for span: Array in named.get(key, []):
				if tick >= int(span[0]) and tick <= int(span[1]):
					most = span[2]
					worst[span[0]] = maxf(worst.get(span[0], 0.0), found[key][tick])
			if found[key][tick] > most:
				fault = "%.0f %s at tick %d, %.0f at most" % [found[key][tick], what, tick, most]
		t.ok(fault.is_empty(), "%s elbow: %s" % [key, fault])
		for span: Array in named.get(key, []):
			t.ok(float(worst.get(span[0], 0.0)) > good - 1.0, "%s reads under %.0f %s from tick %d now: take that span off" % [key, good, what, span[0]])
	for key: String in named:
		t.ok(found.has(key), "%s is named and was not measured" % key)


## Adds {"Strike|lands|Left": {tick: reading}} to found: degrees past, then
## centimetres behind the back with the hand below the shoulder. False where no
# draw of the strike was measured: none, or only a timed blow's lead-in.
static func measure(view: Node, strike: RefCounted, name: String, far: int,
		found: Array) -> bool:
	var model: Node3D = view.model(0)
	model.reset()
	var draws: Array = ArmDraws.of(strike, name, far)
	if draws.is_empty():
		return false
	var how: String = {HIT: "lands", AWAY: "misses", CLOSE: "close"}[far]
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	var measured: int = 0
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		model.settle(1.0 / 60.0)
		if not draw[3]:
			continue
		measured += 1
		var rig: RefCounted = model.retarget.rig
		var chest: Basis = rig.turned("UpperChest")
		var back: Basis = chest.inverse()
		var world: Basis = model.global_transform.basis
		for side: String in ["Left", "Right"]:
			var sign_of: float = -1.0 if side == "Left" else 1.0
			var s: Vector3 = rig.at(side + "UpperArm")
			var e: Vector3 = rig.at(side + "LowerArm")
			var h: Vector3 = rig.at(side + "Hand")
			var angle: float = Bend.angle(s, e, h, chest, sign_of)
			var may: Vector3 = Bend.limits(s, h, chest, sign_of)
			var past: float = 0.0 if is_nan(angle) else maxf(0.0, maxf(angle - may.z, may.x - angle))
			var behind: float = 0.0
			if (world * (h - s)).y < 0.0:
				# The rear elbow drawn back to the hip is how a staff is struck with.
				var elbow: float = -(back * (e - s)).x if side == "Left" else 0.0
				behind = maxf(0.0, maxf(elbow, -(back * (h - s)).x)) * 100.0
			var key: String = "%s|%s|%s" % [name, how, side]
			var tick: int = int(draw[2])
			for i: int in 2:
				if not found[i].has(key):
					found[i][key] = {}
				found[i][key][tick] = maxf(found[i][key].get(tick, 0.0), [past, behind][i])
	return measured > 0
