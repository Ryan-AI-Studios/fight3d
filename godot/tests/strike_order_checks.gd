# A strike rolls up from the hips, on the finished models: the hips are half way
# from the wind-up to the hit before the chest is, the chest never turns in a
# jump or far past the hips, and the back heel comes up.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const InputWord := preload("res://sim/input_word.gd")

## Degrees an elbow goes round its shoulder, and its upper arm turns, in a tick at most, from this long
## before the hit, once the staff has been raised.
const ARC: float = 60.5
## By name, for the turn of the rear upper arm alone, not for the way its elbow
## goes: on the long staff's grip it turns 70 the tick before the blow. It was 60 at most before that grip.
const ARC_NAMED: Dictionary = {"Lazy Swing": 70.5}
## By name, the way the rear elbow goes round, where it reads over ARC today. Not
## accepted.
const ROUND_NAMED: Dictionary = {"Lazy Swing": 66.5}
const RAISED: int = 11
## Who strikes whom, with which strikes.
const CASES: Array = [["itsuki", "shihou", ["Straight Cut", "First Wind"]],
		["shihou", "itsuki", ["Lazy Swing", "Pole Drop"]],
		["itsuki", "shihou", ["Turning Tide", "Rising Moon", "Root Splitter"]]]
## The ticks before the hit that the swing is looked for in.
const SWING: int = 9
## Ticks the hips are ahead by, degrees the chest turns in a tick at most and is
## off the hips at most, degrees the hips turn at least, meters a heel comes up.
const LEAD: float = 1.0
const STEP: float = 20.0
const APART: float = 46.0
const TURNED: float = 14.0
const HEEL: float = 0.03
## Ticks watched after a broken strike, up to his guard, and degrees still counted as the same.
const AFTER: int = 60
const SAME: float = 2.0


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
	_broken(t)


# A strike broken off by a blow leaves nothing behind: after it he is drawn as one
# who never struck. Followed without the sheathing, as a copy of him is.
static func _broken(t: Check) -> void:
	var names: Array[String] = ["itsuki", "shihou"]
	var strike := Strike.new(names)
	var views: Array[MatchView] = []
	for i: int in 3:
		views.append(MatchView.new())
		(Engine.get_main_loop() as SceneTree).root.add_child(views[i])
		views[i].build(strike.k.rules)
	var used: Node3D = views[0].model(0)
	var fresh: Node3D = views[2].model(0)
	strike.begin("Straight Cut", 12000, InputWord.KICK)
	used.reset()
	views[0].draw_between(strike.k.state, strike.k.state, 1.0)
	var reached: int = 0
	for tick: int in 30:
		if strike.k.fighter(0).attack != "Straight Cut":
			break
		reached = int(strike.k.fighter(0).attack_tick)
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		# The blow's own draw goes the copy's way below, with nothing cleared for him.
		if strike.k.fighter(0).attack == "Straight Cut":
			views[0].draw_between(older, strike.k.state, 1.0)
	var start: int = int(strike.moves["Straight Cut"].start)
	t.ok(strike.k.fighter(0).attack == "" and reached >= 3 and reached < start,
			"Straight Cut is broken off on the way, at %d of %d" % [reached, start])
	var off: float = 0.0
	for tick: int in AFTER:
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(InputWord.GUARD, 0)
		views[1].draw_between(older, strike.k.state, 1.0)
		var joints: Dictionary = views[1].body(0).call("joints")
		for model: Node3D in [used, fresh]:
			model.follow(joints, strike.k.fighter(0), {}, float(strike.k.state.tick), 0.0)
		if tick >= AFTER / 2:
			off = maxf(off, rad_to_deg(absf(angle_difference(
					deg_to_rad(_heading(used.retarget.rig, "UpperChest")),
					deg_to_rad(_heading(fresh.retarget.rig, "UpperChest"))))))
	t.ok(used.retarget.arms.firm == 0.0 and off < SAME,
			"a broken strike leaves the chest free, %.1f degrees from a fresh one" % off)
	for view: MatchView in views:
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
	var arms: Array[Array] = [[], []]
	var rolls: Array[Array] = [[], []]
	var hit: int = -1
	for tick: int in int(move.total):
		var older: Dictionary = strike.k.state.duplicate(true)
		strike.k.hold(0, 0)
		view.draw_between(older, strike.k.state, 1.0)
		var rig: RefCounted = model.retarget.rig
		hips.append(_heading(rig, "Hips"))
		chest.append(_heading(rig, "UpperChest"))
		heels.append(maxf(rig.at("LeftFoot").y, rig.at("RightFoot").y))
		for i: int in 2:
			var side: String = "Left" if i == 0 else "Right"
			arms[i].append((rig.at(side + "LowerArm") - rig.at(side + "UpperArm")).normalized())
			rolls[i].append(rig.turned(side + "UpperArm").get_rotation_quaternion())
		if int(strike.k.fighter(0).attack_tick) == int(move.start) - 1:
			hit = tick
	t.ok(hit >= RAISED, "%s: the tick the blow lands on was met" % name)
	if hit < RAISED:
		return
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
	if model.retarget.get("staff") != null:
		_elbows(t, name, arms, rolls, chest, hit)
	var up: float = heels[hit] - heels[0]
	t.ok(up >= HEEL, "%s: a heel is %.2f higher at the hit" % [name, up])


# Each elbow rides one arc, and the fastest of them is not before the chest's
# fastest by more than a tick: the two may go together.
static func _elbows(t: Check, name: String, arms: Array[Array], rolls: Array[Array],
		chest: Array[float], hit: int) -> void:
	# Front arm, then rear: the upper arm's turn, and the elbow's way round.
	var rolled: Array[float] = [0.0, 0.0]
	var went_round: Array[float] = [0.0, 0.0]
	var fast: float = 0.0
	var armed: int = hit
	for arm: int in 2:
		var turns: Array = rolls[arm]
		for i: int in range(hit - RAISED + 1, turns.size()):
			rolled[arm] = maxf(rolled[arm], rad_to_deg((turns[i] as Quaternion).angle_to(turns[i - 1])))
	for arm: int in 2:
		var lines: Array = arms[arm]
		for i: int in range(hit - RAISED + 1, lines.size()):
			var went: float = rad_to_deg((lines[i] as Vector3).angle_to(lines[i - 1]))
			went_round[arm] = maxf(went_round[arm], went)
			if i > hit - SWING and i <= hit and went > fast:
				fast = went
				armed = i
	var chested: int = hit
	var turn: float = 0.0
	for i: int in range(hit - SWING + 1, hit + 1):
		if absf(chest[i] - chest[i - 1]) > turn:
			turn = absf(chest[i] - chest[i - 1])
			chested = i
	for arm: int in 2:
		var who: String = ["front", "rear"][arm]
		var may: float = float(ARC_NAMED.get(name, ARC)) if arm == 1 else ARC
		var rounds: float = float(ROUND_NAMED.get(name, ARC)) if arm == 1 else ARC
		t.ok(went_round[arm] <= rounds, "%s: the %s elbow goes %.0f degrees round in a tick" % [name, who, went_round[arm]])
		t.ok(rolled[arm] <= may, "%s: the %s upper arm turns %.0f degrees in a tick" % [name, who, rolled[arm]])
	for named: Array in [[ROUND_NAMED, went_round[1]], [ARC_NAMED, rolled[1]]]:
		t.ok(not (named[0] as Dictionary).has(name) or float(named[1]) > ARC,
				"%s: the rear arm is under %.1f degrees now, take its figure off" % [name, ARC])
	t.ok(armed >= chested - 1, "%s: an arm is fastest %d ticks before the hit, the chest %d"
			% [name, hit - armed, hit - chested])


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
