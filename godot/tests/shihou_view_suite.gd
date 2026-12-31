# Shihou as drawn: nothing of him goes under the floor, staff and tail included,
# and every blow of either fighter on the other meets its flash.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Measure := preload("res://tests/contact_measure.gd")
const Picture := preload("res://tests/contact_picture_suite.gd")
const Loader := preload("res://data/loader.gd")
const Match := preload("res://sim/match.gd")
const Bodies := preload("res://view/bodies.gd")
const Units := preload("res://view/units.gd")
const Gait := preload("res://view/gait.gd")
const Strike := preload("res://view/monkey/monkey_strike.gd")
const Travel := preload("res://view/monkey/monkey_travel.gd")
const Moves := preload("res://view/monkey/monkey_moves.gd")
const Tail := preload("res://view/monkey/tail.gd")

## How far the weapon may be from the flash, in meters.
const MEETS: float = 0.27
## These three of his close strikes may be farther. The burst is read off the
## plain figure, whose elbow and knee stand short of the finished model's, and a
## jumper or a crouching one is out of the plain staff's way. Task m1-20c reads
## the burst from the finished bodies and takes these out again.
const SHORT: Dictionary = {"Elbow Room": 0.67, "Knock Knock": 0.47, "Stub": 0.4}
## Every action a fighter is drawn in, but an attack.
const ACTIONS: Array[String] = ["idle", "walk", "guard", "duck", "blockstun", "stagger",
	"takeoff", "air", "land", "launched", "fall", "lie", "roll", "rise", "dash", "run", "throw",
	"holding", "held", "toss", "broke", "deflect", "perch", "hop_off", "false_step",
	"stone_echo"]


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	_floor(t, rules)
	_meets(t, rules)
	_speeds(t, rules)
	_stands(t, rules)
	_acts(t, rules)
	_edges(t)
	await (Engine.get_main_loop() as SceneTree).process_frame


func _floor(t: Check, rules: Dictionary) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var state: Dictionary = Match.new_state(rules)
	var fighter: Dictionary = state.fighters[0]
	for action: String in ACTIONS:
		fighter.action = action
		var lowest: float = INF
		for tick: int in 60:
			fighter.action_tick = tick
			body.call("pose", fighter, rules, float(tick), 0.0, {})
			lowest = minf(lowest, _lowest(body))
		t.ok(lowest >= -0.001, "%s: nothing under the floor (%.3f)" % [action, lowest])
	for name: String in rules.fighters[0].moves:
		var move: Dictionary = rules.fighters[0].moves[name]
		var lowest: float = INF
		var chest := Vector3(float(move.reach) / Units.METER, 1.2, 0.0)
		for tick: int in int(move.total) + 1:
			fighter.action = "attack"
			fighter.attack = name
			fighter.attack_tick = tick
			fighter.action_tick = tick
			var last: int = int(move.start) + int(move.live) - 1
			fighter.y = 0
			if move.direction == "air":
				fighter.y = 6000
			elif move.direction == "up" and tick >= int(rules.combat.up_off_ground_from) and tick <= last:
				fighter.y = rules.combat.up_height
			body.position = Vector3.UP * float(fighter.y) / Units.METER
			body.call("pose", fighter, rules, float(tick), float(tick), {"chest": chest})
			lowest = minf(lowest, _lowest(body) + body.position.y)
		t.ok(lowest >= -0.001, "%s: nothing under the floor (%.3f)" % [name, lowest])
	body.free()


# The lowest of both staff ends, the tail and the ankles, in the body's parent.
func _lowest(body: Node3D) -> float:
	var joints: Dictionary = body.call("joints")
	var staff: Transform3D = joints.staff
	var lowest: float = minf((staff * Vector3(0.9, 0.0, 0.0)).y, (staff * Vector3(-0.9, 0.0, 0.0)).y)
	for point: Vector3 in body.call("tail_points"):
		lowest = minf(lowest, point.y)
	for ankle: Vector3 in joints.ankles:
		lowest = minf(lowest, ankle.y)
	return lowest


func _meets(t: Check, rules: Dictionary) -> void:
	var both: Array[String] = ["shihou", "shihou"]
	for cross: bool in [true, false]:
		# Side cases too, against himself as against Itsuki.
		var measure := Measure.new(rules if cross else Loader.load_rules(both).rules)
		measure.cross = true
		for entry: Array in measure.moves():
			var own: bool = entry[0] == 0
			# Itsuki on his own kind is contact_suite.gd's.
			if not own and not cross:
				continue
			var worst: float = 0.0
			var seen: int = 0
			var highest: float = 0.0
			var move: Dictionary = measure.rules.fighters[entry[0]].moves[entry[1]]
			if int(move.energy) != 0 or int(move.ultimate) != 0:
				continue
			for case: Dictionary in measure.measure(entry[0], entry[1]):
				# Itsuki's blows from beside are aimed as they are at Itsuki.
				# Itsuki's blows from beside miss by as much against Itsuki, so
				# they are his own poses' to mend.
				if case.hit and (own or case.get("side", 0) == 0):
					worst = maxf(worst, case.placed)
					seen += 1
					if move.height == "high" and case.target == "standing":
						highest = maxf(highest, case.aim.y)
			var against: String = "the other" if cross else "his own"
			t.ok(seen > 0, "%s on %s is measured at all" % [entry[1], against])
			t.ok(worst <= float(SHORT.get(entry[1], MEETS)),
					"%s on %s meets its flash (%.2f m)" % [entry[1], against, worst])
			if highest > 0.0:
				var target: int = 1 - int(entry[0]) if cross else int(entry[0])
				var tall: float = float(measure.rules.fighters[target].height) / Units.METER
				t.ok(highest <= tall, "%s is aimed no higher than their head" % entry[1])
		measure.free_bodies()


# The same most in one tick as contact_picture_suite.gd has for Itsuki.
func _speeds(t: Check, rules: Dictionary) -> void:
	var measure := Measure.new(rules)
	for name: String in rules.fighters[0].moves:
		var move: Dictionary = rules.fighters[0].moves[name]
		for spot: Array in measure.corners(0, name):
			var most: Dictionary = measure.speeds(0, name, spot[0], spot[1])
			var where: String = "%s aimed at %d, %d" % [name, spot[0], spot[1]]
			if move.kind == "kick":
				# A body going over carries its hips as far as the flying knee does.
				t.ok(most.hips <= (Picture.KNEE_HIPS if name == "Shoulder Roll" else Picture.HIPS), "%s: the hips move %.2f m in a tick" % [where, most.hips])
				t.ok(most.foot <= Picture.FOOT, "%s: the foot moves %.2f m in a tick" % [where, most.foot])
			else:
				t.ok(most.blade < Picture.BLADE, "%s: the staff turns %.0f degrees in a tick" % [where, most.blade])
	measure.free_bodies()


# The match hands every body the walk's stance, which is Itsuki's: he keeps his.
func _stands(t: Check, rules: Dictionary) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var fighter: Dictionary = Match.new_state(rules).fighters[0]
	var walking: Dictionary = {"hip": Gait.STAND_HIP, "lean": Gait.STAND_LEAN, "feet": [
			Vector3(Gait.REST[0].x, Gait.ANKLE, Gait.REST[0].y),
			Vector3(Gait.REST[1].x, Gait.ANKLE, Gait.REST[1].y)]}
	body.call("pose", fighter, rules, 0.0, 0.0, walking)
	var hips: float = (body.get("_hips") as Node3D).position.y
	var feet: Array = body.call("joints").ankles
	t.ok(hips < 0.65, "low in a match too (hips %.2f m)" % hips)
	t.ok((feet[0] as Vector3).distance_to(feet[1]) > 0.6, "and wide")
	body.free()


# A throw, being held and a Deflect are not drawn as his guard.
func _acts(t: Check, rules: Dictionary) -> void:
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	var fighter: Dictionary = Match.new_state(rules).fighters[0]
	body.call("pose", fighter, rules, 10.0, 0.0, {})
	var guard: Transform3D = body.call("joints").staff
	for action: String in ["throw", "holding", "toss", "held", "broke", "deflect"]:
		fighter.action = action
		body.call("pose", fighter, rules, 10.0, 0.0, {})
		var staff: Transform3D = body.call("joints").staff
		t.ok(staff.origin.distance_to(guard.origin) > 0.2
				or staff.basis.x.angle_to(guard.basis.x) > 0.5, action + " is its own pose")
	body.free()


# Places a strip of frames does not show: between ticks, the ends of the staff,
# and straight up.
func _edges(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["shihou", "itsuki"]).rules
	var ready: Dictionary = Strike._ready_pose()
	var low := Vector2(INF, INF)
	for n: int in 41:
		var pose: Dictionary = Travel.tumble(11.0 + n * 0.05, ready, ready)
		low = low.min(Vector2(pose.get("tuck", 0.0), pose.get("hop", 0.0)))
	t.ok(low.x > -0.001 and low.y > -0.001,
			"the tumble ends without stretching or sinking (%.2f, %.2f)" % [low.x, low.y])
	var vault: Dictionary = rules.fighters[0].moves["Vaulting Kick"]
	var past: float = 0.0
	for far: float in [1.0, 1.6, 2.4]:
		for half: int in int(vault.total) * 2:
			var pose: Dictionary = Travel.vault(half * 0.5, vault, ready, Vector3(far, 1.15, 0.0))
			past = maxf(past, maxf(absf(pose.grip), absf(pose.grip2)) - Travel.HALF)
	t.ok(past < 0.001, "no hand past the end of the vaulting staff (%.2f m)" % past)
	var sweep: Dictionary = rules.fighters[0].moves["Lazy Swing"]
	var mark := Vector3(1.2, 2.0, 0.3)
	var blow: Dictionary = Strike._landed(sweep, Moves.of(sweep), mark, 0.0)
	mark.y += float(Moves.of(sweep).get("aim", 0.0))
	var want: float = (mark - (blow.hand as Vector3)).normalized().y
	t.ok(absf((blow.dir as Vector3).y - want) < 0.001,
			"a level swing points as high as its mark (%.3f, not %.3f)" % [blow.dir.y, want])
	var tail: Array[Vector3] = Tail.points(Vector3.ZERO, Basis.IDENTITY, Vector3.ZERO, 0.8, 8,
			0.0, 0.035)
	t.ok(tail[0].y >= 0.035, "a root down at the floor is drawn above it (%.3f)" % tail[0].y)
	var scratch: Dictionary = rules.fighters[0].moves["Scratch"]
	var clawed: Dictionary = Strike._landed(scratch, Moves.of(scratch), Vector3(1.6, 1.0, 0.0), 0.0)
	var from := Vector3(0.1 + float(clawed.drive) + 0.42 * sin(float(clawed.lean)),
			float(clawed.hip) + 0.43 * cos(float(clawed.lean)), -0.14)
	var reached: float = from.distance_to(clawed.claw)
	t.ok(reached <= Strike.CLAW, "the claw is within the arm's reach (%.2f m)" % reached)
	var body: Node3D = Bodies.make("Shihou", 1.55, 0)
	body.call("pose", Match.new_state(rules).fighters[0], rules, 0.0, 0.0, {})
	body.position.y = 0.0
	body.set("_tail_shape", Vector3(-1.4, 0.0, 0.0))
	body.call("_wag")
	var lowest: float = INF
	for point: Vector3 in body.call("tail_points"):
		lowest = minf(lowest, point.y)
	t.ok(absf(lowest - float(body.get("TAIL_THICK"))) < 0.002,
			"the tail lies on the floor (%.3f)" % lowest)
	body.set("_by", "claw")
	var shoulder := Vector3(0.0, float(body.get("_trunk")) * 0.85,
			-1.55 * float(body.get("SHOULDER")))
	for way: Vector3 in [Vector3.UP, Vector3.DOWN]:
		body.call("_point_striker", shoulder + way * 0.5, Transform3D.IDENTITY)
		var turned: Basis = (body.get("_striker_root") as Node3D).transform.basis
		t.ok(absf(absf(turned.determinant()) - 1.0) < 0.01, "a claw straight %s keeps its shape" % way)
	body.free()
