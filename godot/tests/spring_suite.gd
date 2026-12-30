# Springing up: Jump pressed as he lies, or in the last ticks of the way down.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Sounds := preload("res://view/sound/match_sounds.gd")
const InputWord := preload("res://sim/input_word.gd")

## A knockdown, a launch and a throw.
const WAYS: Array[String] = ["Slide", "Rising Moon", "throw"]


func run(t: Check) -> void:
	for way: String in WAYS:
		_springs(t, way)
		_early(t, way)
		_no_late_jump(t, way)
	_held(t)
	_before_the_rest(t)
	_not(t)
	_rewound(t)
	_heard(t)
	_every_fall(t, ["itsuki", "shihou"])
	_every_fall(t, ["shihou", "itsuki"])
	_at_the_edge(t)
	_as_a_rise(t)


# Player 2 put down, the given number of ticks run. At 0 the blow has just begun.
static func _struck(way: String) -> Kit:
	var k := Kit.new()
	k.reset()
	if way == "throw":
		k.place(1, 5000, 0)
		k.place(0, -4000, 0)
		k.hold(InputWord.THROW)
	else:
		k.place(0, -7000, 0)
		k.place(1, 7000, 0)
		Attacks.begin(k.fighter(0), k.fighter(1), way, true)
	return k


# The ticks from the blow until player 2 lies.
static func _landing(way: String) -> int:
	var k: Kit = _struck(way)
	for i: int in 300:
		k.hold(0)
		if k.fighter(1).action == Reactions.LIE:
			return i + 1
	return -1


# Runs until player 2 is neither down nor in the air and says how many ticks
# his action of this name took.
static func _through(k: Kit, action: String) -> int:
	var ticks: int = 0
	for i: int in 120:
		if k.fighter(1).action != action:
			return ticks
		ticks += 1
		k.hold(0)
	return ticks


func _springs(t: Check, way: String) -> void:
	var landing: int = _landing(way)
	var k: Kit = _struck(way)
	k.hold(0, 0, landing + 3)
	k.hold(0, InputWord.JUMP)
	t.equal(k.fighter(1).action, Reactions.SPRING, way + ": a Jump as he lies")
	t.equal(_through(k, Reactions.SPRING), int(k.rules.combat.spring_ticks), way + ": how long it takes")
	t.equal(k.fighter(1).action, "idle", way + ": then he is free")
	t.equal(int(k.fighter(1).throw_safe), int(k.rules.combat.throw_safe_ticks),
			way + ": no throw for a while")
	t.equal(int(k.fighter(1).down_by), Reactions.NOT_DOWN, way + ": nothing of the fall is left")
	k.hold(0, 0, 12)
	t.equal([k.fighter(1).action, k.fighter(1).y], ["idle", 0], way + ": and makes no jump")


# A press on the way down counts for its last ticks only.
func _early(t: Check, way: String) -> void:
	var landing: int = _landing(way)
	var k := Kit.new()
	var kept: int = k.rules.combat.spring_press_ticks
	var ran: int = 0
	for case: Array in [[1, true], [kept, true], [kept + 4, false]]:
		var ahead: int = case[0]
		# A throw's fall can be shorter than the memory: nothing to show then.
		k = _struck(way)
		k.hold(0, 0, maxi(landing - 1 - ahead, 0))
		if k.fighter(1).action not in [Reactions.FALL, Reactions.LAUNCHED]:
			continue
		ran += 1
		k.hold(0, InputWord.JUMP)
		# He lies for a tick first: a spring straight off the fall is wrong.
		for i: int in 300:
			if k.fighter(1).action in [Reactions.LIE, Reactions.SPRING]:
				break
			k.hold(0)
		t.equal(k.fighter(1).action, Reactions.LIE, "%s: %d ahead, he comes to lie" % [way, ahead])
		k.hold(0)
		t.equal(k.fighter(1).action == Reactions.SPRING, case[1],
				"%s: a Jump %d ticks before he lies" % [way, ahead])
	t.ok(landing > 0 and ran == 3, "%s: all three early presses were tried, %d" % [way, ran])


# The longer memory starts a spring or runs out: whenever it was pressed on the
# way down, no jump comes after getting up by guard or by rolling.
func _no_late_jump(t: Check, way: String) -> void:
	var landing: int = _landing(way)
	var jumped: Array[String] = []
	var kept: int = Kit.new().rules.combat.spring_press_ticks
	var ran: int = 0
	for ahead: int in kept + 8:
		for after: int in [InputWord.GUARD, InputWord.UP]:
			var k: Kit = _struck(way)
			k.hold(0, 0, maxi(landing - 1 - ahead, 0))
			if k.fighter(1).action not in [Reactions.FALL, Reactions.LAUNCHED]:
				continue
			ran += 1
			k.hold(0, InputWord.JUMP)
			for i: int in 120:
				k.hold(0, after)
				if k.fighter(1).action in ["takeoff", "air"]:
					jumped.append("%d ahead, then %d" % [ahead, after])
					break
	t.ok(landing > 0 and ran > 0, "%s: the late jumps were tried" % way)
	t.ok(jumped.is_empty(), "%s: a press on the way down makes no jump, but %s" % [way, jumped])


func _held(t: Check) -> void:
	var k: Kit = _struck("Slide")
	var ahead: int = int(k.rules.combat.spring_press_ticks) + 4
	k.hold(0, 0, _landing("Slide") - 1 - ahead)
	t.equal(k.fighter(1).action, Reactions.FALL, "still on his way down")
	k.hold(0, InputWord.JUMP, ahead + 8)
	t.equal(k.fighter(1).action, Reactions.LIE, "Jump held from before does nothing")


func _before_the_rest(t: Check) -> void:
	for other: int in [InputWord.GUARD, InputWord.UP, InputWord.DOWN]:
		var k: Kit = _struck("Slide")
		k.hold(0, 0, _landing("Slide") + 3)
		k.hold(0, InputWord.JUMP | other)
		t.equal(k.fighter(1).action, Reactions.SPRING, "Jump goes before %d" % other)


func _not(t: Check) -> void:
	for other: int in [InputWord.GUARD, InputWord.UP]:
		var k: Kit = _struck("Slide")
		k.hold(0, 0, _landing("Slide") + 3)
		k.hold(0, other)
		var begun: String = k.fighter(1).action
		k.hold(0, InputWord.JUMP)
		t.equal(k.fighter(1).action, begun, "no spring out of a " + begun)
	var out: Kit = _struck("Slide")
	out.fighter(1).health = 1
	out.hold(0, 0, _landing("Slide") + 3)
	out.hold(0, InputWord.JUMP)
	t.ok(out.fighter(1).action != Reactions.SPRING, "none when knocked out")


# Every move of either fighter that knocks down or launches can be sprung up
# from, struck from either side of the camera.
func _every_fall(t: Check, names: Array[String]) -> void:
	var moves: Dictionary = Kit.new(names).rules.fighters[0].moves
	var tried: int = 0
	for move: String in moves:
		if not String(moves[move].get("on_hit", "")) in ["knockdown", "launch"]:
			continue
		for facing: int in [-1, 1]:
			var k := Kit.new(names)
			k.place(0, -7000 * facing, 0)
			k.place(1, 7000 * facing, 0)
			Attacks.begin(k.fighter(0), k.fighter(1), move, true)
			for i: int in 900:
				k.hold(0)
				# After a scene he lies a while before he can do anything.
				if k.fighter(1).action == Reactions.LIE and k.state.scene_left == 0 \
						and k.state.freeze == 0 and int(k.fighter(1).action_tick) > 0:
					break
			# A move the loser cannot reach from here, or one that wins the round.
			if k.fighter(1).action != Reactions.LIE or k.fighter(1).health <= 0:
				continue
			k.hold(0, InputWord.JUMP)
			tried += 1
			t.equal(k.fighter(1).action, Reactions.SPRING, "%s on %s: springs up" % [move, names[1]])
	t.ok(tried >= 8, "%s's falls tried: %d" % [names[0], tried])


# At the wall he springs up where he lies.
func _at_the_edge(t: Check) -> void:
	var k := Kit.new()
	var far: int = k.rules.arena.radius
	k.place(0, far - 14000, 0)
	k.place(1, far, 0)
	Attacks.begin(k.fighter(0), k.fighter(1), "Slide", true)
	for i: int in 300:
		k.hold(0)
		if k.fighter(1).action == Reactions.LIE:
			break
	var at := Vector2i(k.fighter(1).x, k.fighter(1).z)
	k.hold(0, InputWord.JUMP)
	t.equal(k.fighter(1).action, Reactions.SPRING, "at the wall: springs up")
	_through(k, Reactions.SPRING)
	t.equal(Vector2i(k.fighter(1).x, k.fighter(1).z), at, "at the wall: where he lay")


# What is left of a spring is what is left of getting up: only the time differs.
func _as_a_rise(t: Check) -> void:
	var left: Array[Dictionary] = []
	for word: int in [InputWord.GUARD, InputWord.JUMP]:
		var k: Kit = _struck("Slide")
		k.hold(0, 0, _landing("Slide") + 3)
		k.hold(0, word)
		for i: int in 120:
			if k.fighter(1).action == "idle":
				break
			k.hold(0)
		left.append(k.fighter(1).duplicate(true))
	var differ: Array[String] = []
	for key: String in left[0]:
		# The buttons remembered are the ones pressed to get up: they differ.
		if key == "presses":
			continue
		if left[0][key] != left[1][key]:
			differ.append("%s %s %s" % [key, left[0][key], left[1][key]])
	t.ok(differ.is_empty(), "as after getting up, but %s" % [differ])


# Cloth as he kicks and both feet as he lands, once each.
func _heard(t: Check) -> void:
	var k: Kit = _struck("Rising Moon")
	k.hold(0, 0, _landing("Rising Moon") + 3)
	k.hold(0, InputWord.JUMP)
	var sounds := Sounds.new()
	var names: Array[String] = []
	while k.fighter(1).action == Reactions.SPRING:
		sounds.observe([], k.state, k.rules)
		for entry: Array in sounds._waiting:
			names.append(entry[0])
		sounds._waiting.clear()
		k.hold(0)
	sounds.free()
	t.equal(names, ["swing_kick", "land"] as Array[String], "what a spring sounds like")


# Taken back to before the press and run again, it is the same.
func _rewound(t: Check) -> void:
	var k: Kit = _struck("Rising Moon")
	k.hold(0, 0, _landing("Rising Moon") - 4)
	var saved: Dictionary = k.state.duplicate(true)
	k.hold(0, InputWord.JUMP)
	k.hold(0, 0, 12)
	var first: String = var_to_str(k.state)
	k.state = saved
	k.hold(0, InputWord.JUMP)
	k.hold(0, 0, 12)
	t.equal(var_to_str(k.state), first, "the same after a rewind")
