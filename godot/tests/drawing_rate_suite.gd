# A screen may draw more pictures than the match has ticks. Drawn at 144 a
# second, the steps of a chase and of a reel are the ones taken at 60, and with
# the private art no joint moves further from one picture to the next.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const ChaseStep := preload("res://view/model/chase_step.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")

const FAST: float = 144.0
const SPARE: float = 0.02
## Less than this from one tick to the next is standing still, in meters.
const STILL: float = 0.003


func run(t: Check) -> void:
	_steps(t, "a chase", 0.08, false)
	_steps(t, "a reel", -0.05, true)
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no art with a lying pose to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for case: Array in [["a reel", "Turning Tide", 40], ["a flight", "Skyhook", 110]]:
		var slow: float = await _largest(t, case[1], case[2], 60.0)
		var fast: float = await _largest(t, case[1], case[2], FAST)
		t.ok(slow > 0.0, "%s: something is drawn moving" % case[0])
		t.ok(fast <= slow + SPARE, "%s: %.3f m at most from picture to picture, %.3f at 60"
				% [case[0], fast, slow])
	await _shapes(t)
	MatchView.models = models


# Each kind of blow in the air changes his shape as the ticks after it pass: the
# drawing is told how long ago it was, not the match's clock.
func _shapes(t: Check) -> void:
	for case: Array in [["level", "Millwheel", 9], ["rising", "Skyhook", 3], ["downward", "Double Drop", 2]]:
		var s: RefCounted = Lie.new()
		await s._open(["shihou", "itsuki"], 1.2)
		var game: Node = s._game
		_begin(game, "Skyhook")
		var kept: Dictionary = {}
		var ends: Dictionary = {}
		for i: int in 120:
			var his: Dictionary = game.session.state.fighters[1]
			if his.action == Reactions.LAUNCHED and int(his.air_hits) == 0 \
					and int(his.action_tick) == case[2]:
				_begin(game, case[1])
			await s._tick()
			his = game.session.state.fighters[1]
			# Lying, he counts his ticks from nothing again.
			if his.action == Reactions.LAUNCHED and int(his.air_hits) == 1 \
					and int(game.session.state.freeze) == 0:
				kept[int(his.action_tick)] = _shape(game.view.model(1))
				ends[int(his.action_tick)] = _ends(game.view.model(1))
		t.ok(kept.has(7) and kept.has(22), "%s: he is launched and hit again in the air" % case[0])
		var changed: float = 0.0
		for i: int in 21 if kept.has(7) and kept.has(22) else 0:
			changed = maxf(changed, absf(float(kept[7][i]) - float(kept[22][i])))
		t.ok(changed > 0.25, "%s: 7 and 22 ticks after it, two joints are %.2f m further apart"
				% [case[0], changed])
		_moving(t, case[0], ends)
		# Driven down he is arched; by the turn alone his knees would be at his head.
		if case[0] == "downward":
			var knee: float = minf(kept[5][2], kept[5][3]) if kept.has(5) else 0.0
			t.ok(knee > 0.68, "downward: 5 ticks after it his head is %.2f m from the nearer knee" % knee)
		s._front.queue_free()


static func _begin(game: Node, move: String) -> void:
	Attacks.begin(game.session.state.fighters[0], game.session.state.fighters[1], move, true)


# How far his head, hands, knees and feet are from one another, however he is turned.
static func _shape(model: Node3D) -> Array[float]:
	var sk: Skeleton3D = model.get("skeleton")
	var at: Array[Vector3] = []
	for name: String in ["Head", "LeftHand", "RightHand", "LeftLowerLeg", "RightLowerLeg", "LeftFoot",
			"RightFoot"]:
		at.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(name)).origin)
	var far: Array[float] = []
	for i: int in at.size():
		for j: int in range(i + 1, at.size()):
			far.append(at[i].distance_to(at[j]))
	return far


# Nothing holds still in the air: from 14 ticks after a blow each hand and foot
# goes on moving against his hips.
static func _moving(t: Check, kind: String, ends: Dictionary) -> void:
	var gone: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var ticks: int = 0
	# The longest run of ticks in which one of them all but stood.
	var run: Array[int] = [0, 0, 0, 0]
	var longest: int = 0
	for tick: int in ends:
		if tick > 14 and ends.has(tick - 1):
			ticks += 1
			for i: int in gone.size():
				var step: float = (ends[tick][i] as Vector3).distance_to(ends[tick - 1][i])
				gone[i] += step
				run[i] = run[i] + 1 if step < STILL else 0
				longest = maxi(longest, run[i])
	t.ok(longest <= 6, "%s: none of them stands for more than %d ticks together" % [kind, longest])
	var least: float = (gone.min() / ticks) if ticks > 0 else 0.0
	t.ok(least >= 0.01, "%s: the stillest hand or foot goes %.1f cm a tick over %d ticks"
			% [kind, least * 100.0, ticks])


static func _ends(model: Node3D) -> Array[Vector3]:
	var sk: Skeleton3D = model.get("skeleton")
	var inside: Transform3D = sk.get_bone_global_pose(sk.find_bone("Hips")).orthonormalized().affine_inverse()
	var found: Array[Vector3] = []
	for name: String in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
		var at: Vector3 = inside * sk.get_bone_global_pose(sk.find_bone(name)).origin
		found.append(at * sk.global_transform.basis.get_scale().x)
	return found


# Sixteen ticks of a body going this far a tick, drawn this many times a second.
# What the steps covered, how often they began again, and the furthest an ankle
# went between two pictures.
static func _walk(speed: float, back: bool, rate: float) -> Array:
	var steps := ChaseStep.new()
	var move: Dictionary = {} if back else {"start": 16, "travel": 0}
	var covered: float = 0.0
	var began: int = 0
	var furthest: float = 0.0
	var last: Array = []
	var before: float = 0.0
	var clock: float = 1.0
	while clock <= 14.0:
		# As match_view draws: the newer tick, and how far short of it we are.
		var newer: int = ceili(clock - 0.0001)
		var into: float = clock - newer
		var x: float = speed * (clock - 1.0)
		steps.see(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0)), move,
				(0.0 if back else float(newer)) + into, clock, back)
		var joints: Dictionary = {}
		for key: String in ["hips", "trunk", "head", "sword"]:
			joints[key] = Transform3D.IDENTITY
		joints.off_hand = Vector3.ZERO
		joints.ankles = [Vector3(0.2, 0.1, -0.12), Vector3(-0.15, 0.1, 0.12)]
		joints.knees = [Vector3.ZERO, Vector3.ZERO]
		joints.legs = [Vector3.ZERO, Vector3.ZERO]
		steps.into(joints)
		var now: Array = [joints.ankles[0] + Vector3(x, 0.0, 0.0),
				joints.ankles[1] + Vector3(x, 0.0, 0.0)]
		if not last.is_empty():
			for i: int in 2:
				furthest = maxf(furthest, (now[i] as Vector3).distance_to(last[i]))
		last = now
		var so_far: float = steps.get("_covered")
		began += int(so_far > 0.0 and (before == 0.0 or so_far < before))
		covered += so_far - before if so_far >= before else so_far
		before = so_far
		clock += 60.0 / rate
	return [covered, began, furthest]


func _steps(t: Check, what: String, speed: float, back: bool) -> void:
	var slow: Array = _walk(speed, back, 60.0)
	var fast: Array = _walk(speed, back, FAST)
	t.ok(slow[1] == 1 and fast[1] == 1, "%s begins once: %d at 60, %d at 144"
			% [what, slow[1], fast[1]])
	t.ok(absf(float(fast[0]) - float(slow[0])) <= absf(speed), "%s steps as far: %.2f and %.2f m"
			% [what, fast[0], slow[0]])
	# The body goes this far over the ticks watched: so do the steps.
	var body: float = absf(speed) * 13.0
	t.ok(absf(float(slow[0]) - body) <= absf(speed) * 2.0, "%s steps %.2f m as the body goes %.2f"
			% [what, slow[0], body])
	t.ok(float(fast[2]) <= float(slow[2]) + SPARE, "%s: an ankle goes %.3f m a picture, %.3f at 60"
			% [what, fast[2], slow[2]])


# The furthest any joint of player 2 moves from one picture to the next as this
# blow of player 1 lands on him; a flight gets one blow in the air.
static func _largest(t: Check, blow: String, ticks: int, rate: float) -> float:
	var s: RefCounted = Lie.new()
	await s._open(["shihou", "itsuki"] if blow == "Skyhook" else ["itsuki", "shihou"], 1.2)
	var game: Node = s._game
	var fighters: Array = game.session.state.fighters
	Attacks.begin(fighters[0], fighters[1], blow, true)
	var last: Array[Vector3] = []
	var furthest: float = 0.0
	var picture: float = 0.0
	var tick: int = 0
	var older: Dictionary = game.session.state.duplicate(true)
	# Whether the blow did what the case is named for.
	var done: bool = false
	while picture < float(ticks):
		picture += 60.0 / rate
		while tick < ceili(picture - 0.0001):
			older = game.session.state.duplicate(true)
			var his: Dictionary = game.session.state.fighters[1]
			if his.action == Reactions.LAUNCHED and int(his.air_hits) == 0 \
					and int(his.action_tick) == 9 and int(game.session.state.freeze) == 0:
				Attacks.begin(game.session.state.fighters[0], his, "Millwheel", true)
			game.step([0, 0])
			game.view.observe(game.session.state)
			var now_his: Dictionary = game.session.state.fighters[1]
			done = done or (now_his.action == Reactions.LAUNCHED and int(now_his.air_hits) == 1
					if blow == "Skyhook" else now_his.action == Reactions.STAGGER)
			tick += 1
		game.view.draw_between(older, game.session.state, 1.0 - (tick - picture))
		var now: Array[Vector3] = Lie._joints(game.view.model(1))
		for i: int in last.size():
			furthest = maxf(furthest, now[i].distance_to(last[i]))
		last = now
	t.ok(done, "%s does what is measured" % blow)
	s._front.queue_free()
	return furthest
