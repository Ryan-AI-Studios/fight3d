# The ways out of held poses: where a stagger, a miss, a fall or a throw ends,
# the sword comes back over some ticks, and what follows is shown true from its
# first tick. Stand-ins always, and the finished model where its art is there.
extends RefCounted

const Versus := preload("res://modes/versus.gd")
const MatchView := preload("res://view/match_view.gd")
const StandIn := preload("res://view/stand_in.gd")
const Art := preload("res://view/model/art.gd")
const Match := preload("res://sim/match.gd")
const IW := preload("res://sim/input_word.gd")
const Check := preload("res://tests/check.gd")

## The most the point may travel and the blade turn in one tick on a way out: a
## cut's own swing goes further.
const POINT: float = 0.8
const TURN: float = 45.0
## Actions that begin with a sword to bring over, and those that end with one.
const OPEN: Array[String] = ["rise", "broke", "land"]
const CLOSE: Array[String] = ["stagger", "deflect", "throw", "toss"]

var _scene: Versus


# Each case: meters apart, ticks, and from which tick each pair of words is held.
func _cases() -> Dictionary:
	var cut: int = IW.HORIZONTAL
	var grab: int = IW.THROW
	var guard: int = IW.GUARD
	return {
		"hit": [1.6, 80, {0: [cut, 0], 1: [0, 0]}],
		"hit, then guard": [1.6, 80, {0: [cut, 0], 1: [0, 0], 16: [0, guard]}],
		"hit, then attack": [1.6, 100, {0: [cut, 0], 1: [0, 0], 39: [0, cut], 40: [0, 0],
				42: [0, cut], 43: [0, 0]}],
		"knockdown": [1.6, 130, {0: [IW.DOWN | IW.VERTICAL, 0], 1: [0, 0]}],
		"air cut": [6.0, 50, {0: [IW.JUMP, 0], 1: [0, 0], 14: [cut, 0], 15: [0, 0]}],
		"missed deflect": [6.0, 50, {0: [IW.RIGHT | guard, 0], 1: [0, 0]}],
		"caught by a deflect": [1.6, 80, {0: [cut, 0], 1: [0, 0], 8: [0, IW.LEFT | guard], 9: [0, 0]}],
		"caught, then walking": [1.6, 80, {0: [cut, 0], 1: [0, 0], 8: [0, IW.LEFT | guard],
				9: [0, 0], 24: [0, IW.LEFT]}],
		"caught, then walking later": [1.6, 80, {0: [cut, 0], 1: [0, 0], 8: [0, IW.LEFT | guard],
				9: [0, 0], 27: [0, IW.LEFT]}],
		"missed throw": [6.0, 60, {0: [grab, 0], 1: [0, 0]}],
		"throw": [1.2, 120, {0: [grab, 0], 1: [0, 0]}],
		"throw broken": [1.2, 60, {0: [grab, 0], 1: [0, 0], 20: [0, grab], 21: [0, 0]}],
	}


func run(t: Check) -> void:
	var was: bool = MatchView.models
	for models: bool in [false, true]:
		if models and Art.manifest("itsuki").is_empty():
			print("recover_suite: no art, stand-ins only")
			continue
		MatchView.models = models
		_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child(_scene)
		_scene.set_physics_process(false)
		_scene.set_process(false)
		await tree.process_frame
		var cases: Dictionary = _cases()
		for name: String in cases:
			_case(t, cases[name], "%s, %s" % [name, "model" if models else "stand-in"])
		tree.root.remove_child(_scene)
		_scene.free()
	MatchView.models = was


func _sword(i: int) -> Dictionary:
	var model: Node3D = _scene.view.model(i)
	if model != null:
		var sword: Transform3D = model.weapon.global_transform
		return {"tip": sword * Vector3(0.0, 0.0, -1.1), "way": -sword.basis.z.normalized()}
	var blade: Transform3D = _scene.view.body(i).blade().global_transform
	return {"tip": blade * Vector3(0.5, 0.0, 0.0), "way": blade.basis.x.normalized()}


func _case(t: Check, case: Array, what: String) -> void:
	_scene.effects.clear()
	_scene.session.state = Match.new_state(_scene.session.rules)
	_scene.session.state.phase = "fight"
	_scene._older = _scene.session.state.duplicate(true)
	for i: int in 2:
		_scene.session.state.fighters[i].x = roundi(case[0] * 5000.0) * (-1 if i == 0 else 1)
	for i: int in 20:
		_scene.step([0, 0])
		_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	var last: Array = [_sword(0), _sword(1)]
	var was: Array = ["idle", "idle"]
	var out: Array[int] = [0, 0]
	var words: Array = [0, 0]
	var point: float = 0.0
	var turn: float = 0.0
	var false_first: Array = []
	var ways: int = 0
	for tick: int in int(case[1]):
		words = (case[2] as Dictionary).get(tick, words)
		_scene.step(words)
		# Half way to the new state as well: frames fall between ticks.
		for blend: float in [0.5, 1.0]:
			_scene.view.draw_between(_scene._older, _scene.session.state, blend)
			for i: int in 2:
				var action: String = _scene.session.state.fighters[i].action
				var now: Dictionary = _sword(i)
				# A blow lands at once; only what follows a held pose is measured.
				if action != was[i] and (action in OPEN or was[i] in CLOSE and action != "stagger"):
					out[i] = 10
					ways += 1
				elif action in ["stagger", "held", "fall"] and action != was[i]:
					out[i] = 0
				var held: bool = action in CLOSE and int(_scene.session.state.fighters[i].action_tick) > 10
				if (out[i] > 0 or held) and not (action == "deflect" and was[i] != "deflect"):
					point = maxf(point, (now.tip as Vector3).distance_to(last[i].tip))
					turn = maxf(turn, rad_to_deg((now.way as Vector3).angle_to(last[i].way)))
				if blend == 1.0 and was[i] in CLOSE and action in ["guard", "idle", "attack"] \
						and action != was[i] and _scene.view.model(i) == null \
						and not _caught(i):
					var off: float = _off_true(i)
					if off > 1.0:
						false_first.append([action, snappedf(off, 0.1)])
				# The limits are a whole tick's: both frames are measured from its start.
				if blend == 1.0:
					was[i] = action
					# A hit's freeze holds every pose, so the window waits through it.
					out[i] -= int(int(_scene.session.state.freeze) == 0)
					last[i] = now
	print("%s: %d ways, %.2f m, %.0f degrees" % [what, ways, point, turn])
	t.ok(ways > 0, "%s: the case ends a held pose" % what)
	t.ok(point < POINT and turn < TURN, "%s: the sword comes back (%.2f m, %.0f degrees)" % [what, point,
			turn])
	t.ok(false_first.is_empty(), "%s: the next is shown true at once (%s)" % [what, false_first])


# Idle after a Deflect that caught: it can neither hit nor block, and the
# sword is let down over some ticks. A guard or an attack is shown at once.
func _caught(i: int) -> bool:
	var fighter: Dictionary = _scene.session.state.fighters[i]
	return fighter.action == "idle" and int(fighter.riposte) != 0


# How far the drawn blade is from that of a body that never held any other pose.
func _off_true(i: int) -> float:
	var fighter: Dictionary = _scene.session.state.fighters[i]
	var fresh := StandIn.new()
	_scene.view.add_child(fresh)
	fresh.build(float(_scene.session.rules.fighters[i].height) / 10000.0, Color.BLUE)
	var body: Node3D = _scene.view.body(i)
	fresh.transform = body.transform
	fresh.pose(fighter, _scene.session.rules, float(fighter.action_tick), float(fighter.attack_tick))
	var way: Vector3 = fresh.blade().global_transform.basis.x.normalized()
	var off: float = rad_to_deg(way.angle_to(body.blade().global_transform.basis.x.normalized()))
	_scene.view.remove_child(fresh)
	fresh.free()
	return off
