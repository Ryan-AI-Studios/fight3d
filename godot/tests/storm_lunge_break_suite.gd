# Storm Lunge broken off while the let-go hand is on its way back to the hilt: a
# hit, a block, a throw and a rewind each leave that hand where it would be had
# the strike never been made, and nothing of the way back kept. In a throw the
# held pose takes that hand itself from the third tick, so only what is kept shows
# it. And the wrist comes round on the way back, and does not turn over as the
# guard takes the sword after the strike. Needs the art.
extends RefCounted

const ArmDraws := preload("res://tests/arm_draws.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const StillClock := preload("res://view/still_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const Reactions := preload("res://sim/reactions.gd")
const Throws := preload("res://sim/throws.gd")

const MOVE: String = "Storm Lunge"
const BROKEN_BY: Dictionary = {"a hit": Reactions.STAGGER, "a block": Reactions.BLOCKSTUN,
		"a throw": Throws.HELD, "a rewind": ""}
## Ticks after the break by which hips, chest and fingers have eased back, and the
## last looked at.
const SETTLED: int = 10
const LAST: int = 16
## How far the left hand may be from where it would be, in meters.
const NEAR: float = 0.02
## The most the left hand turns in a tick, in degrees, as it comes back and in
## the first ticks of the guard, and how many of those are looked at.
const WRIST: float = 70.0
const GUARD: int = 5


func run(t: RefCounted) -> void:
	if Art.manifest("itsuki").is_empty():
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["itsuki", "shihou"])
	# The second never draws a strike, so that it has nothing of one to keep.
	var views: Array[Node] = [MatchView.new(), MatchView.new()]
	for each: Node in views:
		(Engine.get_main_loop() as SceneTree).root.add_child(each)
		each.build(strike.k.rules)
	var view: Node = views[0]
	var total: int = strike.moves[MOVE].total
	for far: int in [16000, 80000]:
		var draws: Array = ArmDraws.of(strike, MOVE, far)
		_wrist(t, view, draws, total, far, "Shihou")
		for by: String in BROKEN_BY:
			var left: PackedStringArray = []
			var kept: PackedStringArray = []
			for tick: int in range(total - 9, total + 1):
				var off: float = _off(views, draws, tick, BROKEN_BY[by])
				if off > NEAR:
					left.append("%d (%.0f cm)" % [tick, off * 100.0])
				if views[0].model(0).retarget.lunge.regrip > 0.0:
					kept.append(str(tick))
			t.ok(left.is_empty(), "%s at %d broken off by %s: the left hand is not where it would be, from ticks %s"
					% [MOVE, far, by, ", ".join(left)])
			t.ok(kept.is_empty(), "%s at %d broken off by %s: the hand is still on its way back, from ticks %s"
					% [MOVE, far, by, ", ".join(kept)])
	# His chest stands higher, and the hand's way back goes by it.
	var tall := Strike.new(["itsuki", "itsuki"])
	var facing := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(facing)
	facing.build(tall.k.rules)
	for far: int in [16000, 80000]:
		_wrist(t, facing, ArmDraws.of(tall, MOVE, far), total, far, "Itsuki")
	facing.queue_free()
	for each: Node in views:
		each.queue_free()
	MatchView.models = models


# The furthest the left hand is from where the same states put it in a view that
# never saw the strike, once everything has had time to ease back. action "" is a
# rewind to before the strike.
static func _off(views: Array[Node], draws: Array, tick: int, action: String) -> float:
	var view: Node = views[0]
	var model: Node3D = view.model(0)
	_begin(view, action)
	var from: Dictionary = {}
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		model.settle(1.0 / 60.0)
		from = draw[1]
		if int(draw[2]) == tick:
			break
	var after: Array = []
	for n: int in range(1, LAST + 1):
		var state: Dictionary = (draws[0][0] if action == "" else from).duplicate(true)
		state.tick = int(state.tick) + n
		state.freeze = 0
		var fighter: Dictionary = state.fighters[0]
		fighter.merge({"action": "idle" if action == "" else action, "action_tick": n,
				"attack": "", "attack_tick": 0, "stun": 0 if action == "" else 40}, true)
		after.append(state)
	var was: Array[Vector3] = _hands(view, from if action != "" else {}, after)
	_begin(views[1], action)
	var never: Array[Vector3] = _hands(views[1], {}, after)
	var most: float = 0.0
	for n: int in range(SETTLED, LAST):
		most = maxf(most, was[n].distance_to(never[n]))
	return most


# A view that has forgotten. The game's own clock for a rewind, which it has to see.
static func _begin(view: Node, action: String) -> void:
	view._clock = StillClock.new() if action == "" else TickClock.new()
	(view.model(0) as Node3D).reset()


static func _hands(view: Node, last: Dictionary, states: Array) -> Array[Vector3]:
	var model: Node3D = view.model(0)
	var found: Array[Vector3] = []
	var older: Dictionary = states[0] if last.is_empty() else last
	for state: Dictionary in states:
		view.draw_between(older, state, 1.0)
		model.settle(1.0 / 60.0)
		found.append(model.retarget.rig.at("LeftHand"))
		older = state
	return found


func _wrist(t: RefCounted, view: Node, draws: Array, total: int, far: int, other: String) -> void:
	var model: Node3D = view.model(0)
	_begin(view, MOVE)
	var turns: Dictionary = {}
	var last := Quaternion.IDENTITY
	for draw: Array in draws + _guard(draws[-1][1], total):
		view.draw_between(draw[0], draw[1], 1.0)
		var now: Quaternion = model.retarget.rig.turned("LeftHand").get_rotation_quaternion()
		if int(draw[2]) >= total - 8:
			turns[int(draw[2])] = maxf(turns.get(int(draw[2]), 0.0), rad_to_deg(now.angle_to(last)))
		last = now
	var fast: PackedStringArray = []
	for tick: int in turns:
		if turns[tick] > WRIST:
			fast.append("%d (%.0f degrees)" % [tick, turns[tick]])
	t.ok(fast.is_empty(), "%s at %d against %s: the left wrist snaps at the strike's end, on ticks %s"
			% [MOVE, far, other, ", ".join(fast)])


# The ticks after the strike, as the guard takes the sword, numbered on from it.
static func _guard(end: Dictionary, total: int) -> Array:
	var found: Array = []
	var older: Dictionary = end
	for n: int in range(1, GUARD + 1):
		var state: Dictionary = older.duplicate(true)
		state.tick = int(state.tick) + 1
		state.freeze = 0
		var fighter: Dictionary = state.fighters[0]
		fighter.merge({"action": "idle", "action_tick": n, "attack": "", "attack_tick": 0}, true)
		found.append([older, state, total + n])
		older = state
	return found
