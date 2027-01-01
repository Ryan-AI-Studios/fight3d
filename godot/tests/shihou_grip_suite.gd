# How the staff fighter holds his long staff through every strike made with it,
# as the finished model is drawn at 1.6 meters: palms on the staff, wrists,
# elbows and fists, and the staff clear of his body. Needs the art.
extends RefCounted

const Tool := preload("res://tests/make_arm_turns.gd")
const Measure := preload("res://tests/grip_measure.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const BodyShape := preload("res://view/model/body_shape.gd")
const Art := preload("res://view/model/art.gd")

## Held by every strike from this tick before the blow to its end: wrists in
## degrees, palms off the staff's middle line in meters.
const HELD_FROM: int = -6
const WRIST: float = 75.0
## A millimeter over the 6 cm asked, for the measure.
const PALM: float = 0.061
## At the blow: each elbow's angle in degrees (180 is straight), and how far the
## rear hand may be behind the chest, the front one never.
const FRONT := Vector2(130.0, 168.0)
const REAR := Vector2(55.0, 125.0)
const BOTH_STRAIGHT: float = 165.0
const REAR_BEHIND: float = 0.1
## The fists' most off the staff's way, in degrees.
const FIST: float = 25.0
## Round the blow, -4 to +5: the rear upper arm's roll against rest.
const ROLL: float = 65.0

## The strikes accepted outside a limit above, each with its own instead.
const PALM_NAMED: Dictionary = {"Tail Feint": 0.066, "Air Smash": 0.073, "Air Swing": 0.107}
const FRONT_NAMED: Dictionary = {"Pole Drop": Vector2(114.0, 168.0), "Other Way": Vector2(114.0, 168.0),
		"Mountain Fall": Vector2(119.0, 168.0), "Felled Tree": Vector2(118.0, 168.0),
		"Tail Feint": Vector2(130.0, 172.0), "Air Swing": Vector2(130.0, 176.0)}
const REAR_NAMED: Dictionary = {"Lazy Swing": Vector2(46.0, 125.0), "Stone Poke": Vector2(49.0, 125.0)}
const FIST_NAMED: Dictionary = {"Other Way": 38.0, "Tumbling Swing": 39.0, "Air Swing": 32.0}
const ROLL_NAMED: Dictionary = {
		"Pole Drop": 128.0, "Skyhook": 72.0, "Other Way": 70.0,
		"Millwheel": 74.0, "Lazy Swing": 89.0, "Stone Poke": 80.0,
		"Monkey Leap": 85.0, "Air Swing": 77.0, "Five Finger Mountain": 128.0,
		"Mountain Fall": 141.0, "Root and Branch": 119.0, "Felled Tree": 76.0,
		"Air Smash": 94.0}
## Per strike: the most each hand turns in a tick, front then rear, in degrees;
## the least the staff's line comes to the head, neck or chest, and the most it
## is in the trunk or a thigh, both in centimeters.
const BODY: Dictionary = {
		"Pole Drop": [52.0, 63.0, 4.5, 8.0], "Skyhook": [61.0, 62.0, 25.0, 11.5],
		"Other Way": [68.0, 66.0, 10.5, 13.5], "Millwheel": [72.0, 67.0, 24.5, 4.5],
		"Tail Feint": [68.0, 70.0, 4.0, 12.0], "Lazy Swing": [65.0, 68.0, 14.0, 2.5],
		"Stone Poke": [5.0, 31.0, 23.5, 1.5], "Grass Sweep": [50.0, 42.0, 18.0, 8.0],
		"Toe Crusher": [63.0, 63.0, 14.5, 2.0], "Monkey Leap": [68.0, 70.0, 11.5, 2.0],
		"Tumbling Swing": [77.0, 80.0, 4.5, 7.0], "Air Swing": [69.0, 64.0, 22.0, 7.5],
		"Five Finger Mountain": [40.0, 25.0, 3.5, 16.0], "Mountain Fall": [37.0, 62.0, 2.5, 15.5],
		"Root and Branch": [74.0, 45.0, 0.0, 17.5], "Double Drop": [50.0, 69.0, 19.5, 0.5],
		"Felled Tree": [70.0, 60.0, 3.0, 9.5], "Air Smash": [57.0, 61.0, 10.0, 16.0],
		"Stone Rhythm": [43.0, 67.0, 13.5, 3.5]}


func run(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.skip("art", "no art here, so no grip to measure")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var model: Node3D = view.model(0)
	var slices: Array = BodyShape.trunk_of(model.retarget.rig)
	var closed: Array = _fists(view, strike)
	for name: String in BODY:
		var move: Dictionary = strike.k.rules.fighters[0].moves[name]
		# A move out of a jump or off the Perch never comes after the guard
		# picture its draws begin on, so its first tick is turned from none.
		_judge(t, name, _read(view, Tool._ticks(strike, name), name, int(move.start), slices, closed,
				move.direction not in ["air", "perch"]))
	view.queue_free()
	MatchView.models = models


# The way his fists close, at the ready.
static func _fists(view: Node, strike: RefCounted) -> Array:
	var model: Node3D = view.model(0)
	strike.k.reset()
	strike.apart(30000)
	model.reset()
	for i: int in 30:
		strike.k.hold(0, 0)
		view.draw_between(strike.k.state, strike.k.state, 1.0)
	return Measure.fists(model)


# The worst of each measure over the strike's ticks.
static func _read(view: Node, draws: Array, name: String, start: int, slices: Array,
		closed: Array, guarded: bool) -> Dictionary:
	var model: Node3D = view.model(0)
	var found: Dictionary = {"wrist": 0.0, "palm": 0.0, "fist": 0.0, "roll": 0.0, "up": 0.0,
			"turn_front": 0.0, "turn_rear": 0.0, "clear": INF, "deep": 0.0, "elbows": Vector2.ZERO,
			"behind": Vector2.ZERO}
	model.reset()
	view.draw_between(draws[0][0], draws[0][0], 1.0)
	# The first tick is turned to from the guard drawn before it.
	var last: Array = Measure.hands(model) if guarded else []
	for draw: Array in draws:
		view.draw_between(draw[0], draw[1], 1.0)
		# A second blow's first leads in: its last picture is turned from.
		if draw[4] != name:
			last = Measure.hands(model)
		if not draw[3]:
			continue
		var since: int = int(draw[2]) - start
		# The Ultimate's blow starts its scene, where the staff is let go.
		if name == "Five Finger Mountain" and since > 0:
			break
		var hands: Array = Measure.hands(model)
		for i: int in 2:
			if not last.is_empty():
				var key: String = ["turn_front", "turn_rear"][i]
				found[key] = maxf(found[key], rad_to_deg((last[i].turn as Quaternion).angle_to(hands[i].turn)))
		last = hands
		for at: float in Measure.clear(model):
			found.clear = minf(found.clear, at * 100.0)
		for at: float in Measure.inside(model, slices):
			found.deep = maxf(found.deep, at * 100.0)
		if since >= -4 and since <= 5:
			var shoulder: Array = Measure.shoulder(model)
			found.up = maxf(found.up, shoulder[0])
			found.roll = maxf(found.roll, absf(shoulder[1]))
		if since == 0:
			found.elbows = Vector2(hands[0].elbow, hands[1].elbow)
			# A hand above the shoulders may be where it likes.
			found.behind = Vector2(hands[0].behind if hands[0].low else 0.0,
					hands[1].behind if hands[1].low else 0.0)
		if since < HELD_FROM:
			continue
		for i: int in 2:
			found.wrist = maxf(found.wrist, hands[i].wrist)
			found.palm = maxf(found.palm, hands[i].off)
		for at: float in Measure.twisted(model, closed):
			found.fist = maxf(found.fist, at)
	return found


static func _judge(t: RefCounted, name: String, found: Dictionary) -> void:
	var front: Vector2 = FRONT_NAMED.get(name, FRONT)
	var rear: Vector2 = REAR_NAMED.get(name, REAR)
	var body: Array = BODY[name]
	var elbows: Vector2 = found.elbows
	t.ok(found.wrist <= WRIST, "%s: a wrist bent %.0f" % [name, found.wrist])
	t.ok(found.palm <= float(PALM_NAMED.get(name, PALM)), "%s: a palm %.1f cm off the staff" % [name, found.palm * 100.0])
	# The Ultimate's scene starts on its blow: there is no picture of it here.
	if name != "Five Finger Mountain":
		t.ok(elbows.x >= front.x and elbows.x <= front.y, "%s: front elbow %.0f at the blow" % [name, elbows.x])
		t.ok(elbows.y >= rear.x and elbows.y <= rear.y, "%s: rear elbow %.0f at the blow" % [name, elbows.y])
		t.ok(minf(elbows.x, elbows.y) <= BOTH_STRAIGHT, "%s: both arms straight at the blow" % name)
		t.ok(found.behind.x <= 0.0, "%s: the front hand is behind the chest at the blow" % name)
		t.ok(found.behind.y <= REAR_BEHIND, "%s: rear hand %.0f cm behind" % [name, found.behind.y * 100.0])
	t.ok(found.fist <= float(FIST_NAMED.get(name, FIST)), "%s: a fist %.0f off the staff" % [name, found.fist])
	t.ok(found.up <= 0.005, "%s: the rear elbow is above its shoulder" % name)
	t.ok(found.roll <= float(ROLL_NAMED.get(name, ROLL)), "%s: rear upper arm rolled %.0f" % [name, found.roll])
	t.ok(found.turn_front <= body[0], "%s: front hand turns %.0f in a tick" % [name, found.turn_front])
	t.ok(found.turn_rear <= body[1], "%s: rear hand turns %.0f in a tick" % [name, found.turn_rear])
	t.ok(found.clear >= body[2], "%s: staff %.1f cm from head, neck or chest" % [name, found.clear])
	t.ok(found.deep <= body[3], "%s: staff %.1f cm into trunk or thigh" % [name, found.deep])
