# A strike rolls up from the hips, on the finished models: the hips are half way
# from the wind-up to the hit before the chest is, the chest never turns in a
# jump or far past the hips, and the back heel comes up.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")

## Who strikes whom, with which strikes.
const CASES: Array = [["itsuki", "shihou", ["Straight Cut", "First Wind"]],
		["shihou", "itsuki", ["Lazy Swing", "Pole Drop"]]]
## The ticks before the hit that the swing is looked for in.
const SWING: int = 9
## Ticks the hips are ahead by, degrees the chest turns in a tick at most and is
## off the hips at most, degrees the hips turn at least, meters a heel comes up.
const LEAD: float = 1.0
const STEP: float = 20.0
const APART: float = 46.0
const TURNED: float = 14.0
const HEEL: float = 0.03


static func run(t: Check) -> void:
	for who: Array in CASES:
		var names: Array[String] = [who[0], who[1]]
		var strike := Strike.new(names)
		var view := MatchView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		view.build(strike.k.rules)
		for name: String in who[2]:
			_strike(t, strike, view, name)
		view.queue_free()


static func _strike(t: Check, strike: Strike, view: MatchView, name: String) -> void:
	var model: Node3D = view.model(0)
	strike.begin(name, 16000)
	model.reset()
	view.draw_between(strike.k.state, strike.k.state, 1.0)
	var move: Dictionary = strike.moves[name]
	var hips: Array[float] = []
	var chest: Array[float] = []
	var heels: Array[float] = []
	var hit: int = 0
	for tick: int in int(move.total):
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		view.draw_between(older, strike.k.state, 1.0)
		var rig: RefCounted = model.retarget.rig
		hips.append(_heading(rig, "Hips"))
		chest.append(_heading(rig, "UpperChest"))
		heels.append(maxf(rig.at("LeftFoot").y, rig.at("RightFoot").y))
		if int(strike.k.fighter(0).attack_tick) == int(move.start) - 1:
			hit = tick
	var lead: float = _half(chest, hit) - _half(hips, hit)
	t.ok(lead >= LEAD, "%s: the hips go %.1f ticks ahead of the chest" % [name, lead])
	var turned: float = absf(hips[hit] - hips[hit - SWING])
	t.ok(turned >= TURNED, "%s: the hips turn %.0f degrees into it" % [name, turned])
	var step: float = 0.0
	var apart: float = 0.0
	for i: int in range(1, chest.size()):
		step = maxf(step, absf(chest[i] - chest[i - 1]))
		apart = maxf(apart, absf(chest[i] - hips[i]))
	t.ok(step <= STEP, "%s: the chest turns %.0f degrees in a tick" % [name, step])
	t.ok(apart <= APART, "%s: the chest is %.0f degrees off the hips" % [name, apart])
	var up: float = heels[hit] - heels[0]
	t.ok(up >= HEEL, "%s: a heel is %.2f higher at the hit" % [name, up])


static func _heading(rig: RefCounted, bone: String) -> float:
	var ahead: Vector3 = rig.turned(bone) * Vector3.RIGHT
	return rad_to_deg(atan2(-ahead.z, ahead.x))


# The tick, between ticks, that the turn from the wind-up to the hit is half done.
static func _half(headings: Array[float], hit: int) -> float:
	var from: float = headings[hit - SWING]
	var middle: float = (from + headings[hit]) * 0.5
	for i: int in range(hit - SWING + 1, hit + 1):
		var before: float = headings[i - 1]
		if (headings[i] - middle) * (from - middle) <= 0.0 and not is_equal_approx(headings[i], before):
			return i - 1 + clampf((middle - before) / (headings[i] - before), 0.0, 1.0)
	return float(hit)
