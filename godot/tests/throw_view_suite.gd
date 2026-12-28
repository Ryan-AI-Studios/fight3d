# What is drawn of a throw and of a deflected cut: the two close up to the grip,
# the body goes over and lands on its back, the sword stays off the floor and
# swings back without a jump.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const StandIn := preload("res://view/stand_in.gd")
const Contacts := preload("res://view/match_contacts.gd")
const InputWord := preload("res://sim/input_word.gd")

const L: int = InputWord.LEFT
const T: int = InputWord.THROW

var s := Strike.new()
var k: Kit = s.k
var _view: MatchView


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for case: Array in [[0, T, "toward"], [1, T, "toward"], [0, T | L, "away"],
			[1, T | InputWord.RIGHT, "away"]]:
		_thrown(t, tree, case[0], case[1], case[2])
	_knocked(t, tree)
	_broken(t, tree)
	await tree.process_frame


func _start(tree: SceneTree, apart: int) -> void:
	k.reset()
	s.apart(apart)
	_view = MatchView.new()
	tree.root.add_child(_view)
	_view.build(k.rules)


# One tick, then the frames between the two states, each given to look.
func _tick(first: int, second: int, look: Callable = Callable()) -> void:
	var older: Dictionary = k.state.duplicate(true)
	k.hold(first, second)
	for blend: float in [0.25, 0.5, 0.75, 1.0]:
		_view.draw_between(older, k.state, blend)
		if look.is_valid():
			look.call()


func _yaw(player: int) -> float:
	return _view.body(player).rotation.y


# The middle of a body's trunk, in the world.
func _middle(player: int) -> Vector3:
	var body: StandIn = _view.body(player)
	return body.transform * (body._body.transform * Vector3(0.0, body._height * 0.5, 0.0))


func _feet_apart() -> float:
	return Vector2(_view.body(0).position.x - _view.body(1).position.x,
			_view.body(0).position.z - _view.body(1).position.z).length()


func _thrown(t: Check, tree: SceneTree, who: int, word: int, way: String) -> void:
	_start(tree, 12500)
	var words: Array = [0, 0]
	words[who] = word
	_tick(words[0], words[1])
	while k.fighter(who).action != "holding" and k.state.tick < 60:
		_tick(0, 0)
	for i: int in 8:
		_tick(0, 0)
	var label: String = "player %d %s" % [who + 1, way]
	t.ok(_feet_apart() < 0.66, "%s: drawn up to the grip, %.2f m" % [label, _feet_apart()])
	var held: StandIn = _view.body(1 - who)
	var holder: StandIn = _view.body(who)
	var hand: Vector3 = holder.transform * (holder._body.transform * holder.off_hand())
	var to_body: float = Vector2(hand.x - held.position.x, hand.z - held.position.z).length()
	t.ok(to_body < 0.25 and hand.y > 1.0, "%s: the hand is on the body, %.2f m off" % [label, to_body])
	var seen: Dictionary = {"highest": 0.0, "tipped": 0.0, "jump": 0.0, "turn": 0.0, "lowest": 10.0,
			"at": _middle(1 - who), "yaw": _yaw(who)}
	var look: Callable = func() -> void:
		var at: Vector3 = _middle(1 - who)
		seen.jump = maxf(seen.jump, (seen.at as Vector3).distance_to(at))
		seen.at = at
		seen.turn = maxf(seen.turn, absf(angle_difference(seen.yaw, _yaw(who))))
		seen.yaw = _yaw(who)
		seen.highest = maxf(seen.highest, at.y)
		seen.tipped = minf(seen.tipped, (_view.body(1 - who).transform.basis
				* _view.body(1 - who)._body.basis).y.y)
		seen.lowest = minf(seen.lowest, _sword_height(who))
		if k.fighter(1 - who).action == "held":
			seen.lowest = minf(seen.lowest, _sword_height(1 - who))
	for i: int in 80:
		if not k.fighter(1 - who).action in ["held", "fall"]:
			break
		_tick(0, 0, look)
	var highest: float = seen.highest
	var tipped: float = seen.tipped
	var jump: float = seen.jump
	var lowest: float = seen.lowest
	t.ok(rad_to_deg(seen.turn) < 20.0, "%s: the thrower turns without a snap, %.0f degrees a frame at most"
			% [label, rad_to_deg(seen.turn)])
	t.ok(highest > 0.95 and highest < 1.25 and tipped < -0.5, "%s: over at the hip, head down, up to %.2f m" % [label, highest])
	t.ok(jump < 0.2, "%s: with no jump, %.2f m a frame at most" % [label, jump])
	t.ok(lowest > 0.02, "%s: the swords stay off the floor, %.2f m" % [label, lowest])
	var up: Vector3 = _view.body(1 - who).transform.basis * _view.body(1 - who)._body.basis.y
	var front: Vector3 = _view.body(1 - who).transform.basis * _view.body(1 - who)._body.basis.x
	t.ok(absf(up.y) < 0.2 and front.y > 0.9, "%s: lies on its back" % label)
	var side: float = signf(_view.body(1 - who).position.x - _view.body(who).position.x)
	var before: float = -1.0 if who == 1 else 1.0
	t.equal(side, before if way == "toward" else -before, "%s: ends on the right side" % label)
	tree.root.remove_child(_view)
	_view.free()


# A hold broken early, or on the tick of the grab, moves nobody at a jump.
func _broken(t: Check, tree: SceneTree) -> void:
	for at: int in [-3, 1, 2]:
		# After a whole throw, so that there is an earlier hold to mistake.
		_start(tree, 12500)
		_tick(T, 0)
		for i: int in 70:
			_tick(0, 0)
		s.apart(12500)
		for i: int in 40:
			_tick(0, 0)
		var seen: Dictionary = {"jump": 0.0, "at": [_view.body(0).position, _view.body(1).position]}
		var look: Callable = func() -> void:
			for player: int in 2:
				var here: Vector3 = _view.body(player).position
				seen.jump = maxf(seen.jump, (seen.at[player] as Vector3).distance_to(here))
				seen.at[player] = here
		var escapes: int = k.events.filter(func(e: Dictionary) -> bool: return e.kind == "escape").size()
		for tick: int in range(1, 50):
			_tick(T if tick == 1 else 0, T if tick == 17 + at else 0, look)
		var now: int = k.events.filter(func(e: Dictionary) -> bool: return e.kind == "escape").size()
		t.ok(now == escapes + 1 and seen.jump < 0.2,
				"broken %d ticks from the grab: %.2f m a frame at most" % [at, seen.jump])
		tree.root.remove_child(_view)
		_view.free()


func _sword_height(player: int) -> float:
	var body: StandIn = _view.body(player)
	var blade: MeshInstance3D = body.blade()
	var low: float = 10.0
	for end: float in [-0.5, 0.5]:
		var at: Vector3 = blade.position + Vector3(blade.scale.x * end, 0.0, 0.0)
		low = minf(low, (body.transform * (body._body.transform
				* ((blade.get_parent() as Node3D).transform * at))).y)
	return low


# The blade's turn from one drawn frame to the next, around a Deflect.
func _knocked(t: Check, tree: SceneTree) -> void:
	_start(tree, 15000)
	var guard: int = InputWord.GUARD | L
	var most: float = 0.0
	var last := Vector3.ZERO
	var seen: bool = false
	for i: int in 50:
		var older: Dictionary = k.state.duplicate(true)
		k.hold(InputWord.VERTICAL if i == 0 else 0, guard if i == 12 else 0)
		seen = seen or k.fighter(0).action == "stagger"
		for blend: float in [0.25, 0.5, 0.75, 1.0]:
			_view.draw_between(older, k.state, blend)
			var now: Vector3 = (_view.body(0) as StandIn).blade_direction()
			if seen and last != Vector3.ZERO:
				most = maxf(most, rad_to_deg(last.angle_to(now)))
			last = now
	t.ok(seen and most < 25.0, "a deflected sword swings back, %.0f degrees a frame at most" % most)
	tree.root.remove_child(_view)
	_view.free()
