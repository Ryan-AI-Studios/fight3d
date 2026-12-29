# Stone Echo's hop back out of the copy, and when the computer casts it and what
# it does then.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Echoes := preload("res://tests/echo_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Mind := preload("res://modes/computer/mind.gd")
const EchoUse := preload("res://modes/computer/echo_use.gd")
const Levels := preload("res://modes/computer/levels.gd")
const Computer := preload("res://modes/computer/computer.gd")
const StanceLoader := preload("res://data/stance_loader.gd")

const H: int = InputWord.HORIZONTAL
const HOP: int = 10000

var s: Echoes


func run(t: Check) -> void:
	for place: int in 2:
		s = Echoes.new("itsuki", place)
		_hop(t)
		_edge(t)
		_struck(t)
	s = Echoes.new("itsuki", 0)
	_when(t)
	_after(t)
	_flying(t)
	_through(t)
	_next_strike(t)
	_shot_and_copy(t)
	_input(t)


func _cast(distance: int) -> void:
	s.apart(distance)
	s.me().energy = s.full()
	s.cast_now()


func _hop(t: Check) -> void:
	_cast(Echoes.NEAR)
	var x: int = s.me().x
	var side: int = s.me().side
	s.run_out(19)
	t.equal([s.me().x, s.me().echo_x], [x, x], "he has not moved when it appears")
	s.run_out(5)
	var early: int = (x - int(s.me().x)) * side
	t.ok(early > HOP / 4, "off quickly: %d in five ticks" % early)
	s.run_out(15)
	t.equal([(x - int(s.me().x)) * side, s.me().echo_x, s.me().action], [HOP, x, "stone_echo"],
			"a metre back by tick 40, the copy where he cast")
	s.run_out(10)
	t.equal((x - int(s.me().x)) * side, HOP, "and no further")


func _edge(t: Check) -> void:
	var inside: int = int(s.k.rules.arena.radius) - int(s.k.rules.movement.body_radius)
	s.apart(Echoes.NEAR)
	var side: int = s.me().side
	s.k.place(s.who, -side * (inside - 4000), 0)
	s.k.place(1 - s.who, -side * (inside - 4000 - Echoes.NEAR), 0)
	s.me().energy = s.full()
	s.cast_now()
	s.run_out(40)
	t.equal([s.me().x, s.me().echo_x], [-side * inside, -side * (inside - 4000)],
			"at the edge, as far as there is room")


func _struck(t: Check) -> void:
	_cast(Echoes.NEAR)
	var x: int = s.me().x
	s.run_out(24)
	t.ok(s.me().x != x and s.me().action == "stone_echo", "in mid-hop")
	s.k.place(1 - s.who, int(s.me().x) + int(s.me().side) * 12000, 0)
	s.attack("Straight Cut")
	s.run_out(16)
	t.ok(s.events("hit").size() == 1 and s.me().action != "stone_echo", "he can be hit out of it")


# A computer's mind on Shihou that casts whenever it may, seeing this state.
func _use(echo_percent: int = 100) -> EchoUse:
	var level: Dictionary = Levels.of("hard").duplicate()
	level.echo_percent = echo_percent
	var mind := Mind.new(s.k.rules, level, 7, s.who)
	return EchoUse.new(mind)


func _sees(use: EchoUse, distance: int, action: String, tick: int = 0, at: int = 1) -> void:
	s.apart(distance)
	s.me().energy = s.full()
	s.foe().action = action
	s.foe().action_tick = at
	s.k.state.tick = tick
	use._mind.look(s.k.state)


func _starts(distance: int, action: String, at: int = 1, echo_percent: int = 100) -> bool:
	var use: EchoUse = _use(echo_percent)
	_sees(use, distance, action, 0, at)
	return use.start()


func _when(t: Check) -> void:
	t.ok(not _starts(25000, "idle"), "not at a standing opponent 2.5 m off")
	t.ok(not _starts(50000, "idle"), "nor at one too far for the copy ever to reach")
	t.ok(_starts(15000, "fall"), "as the opponent falls within the copy's reach")
	t.ok(not _starts(15000, "lie", 30), "not when there is too little of the fall left")
	t.ok(not _starts(15000, "rise"), "nor as they get up")
	t.ok(not _starts(50000, "fall"), "nor at one fallen out of the copy's reach")
	t.ok(not _starts(15000, "fall", 1, 0), "nor at a level that does not cast")
	for running: bool in [false, true]:
		var use: EchoUse = _use()
		_sees(use, 52000, "idle", 0)
		use.start()
		# Sight is late: two looks to see the second distance.
		_sees(use, 42000, "run" if running else "step", 1)
		_sees(use, 42000, "run" if running else "step", 24)
		t.equal(use.start(), not running, "one walking in from 4 m is waited for, one running is not")


func _after(t: Check) -> void:
	var use: EchoUse = _use()
	_sees(use, 15000, "idle")
	t.equal(use.follow(), -1, "with no copy there is nothing to follow")
	for case: Array in [[15000, "lie", 0], [50000, "idle", 0], [15000, "idle", 1]]:
		use = _use()
		_sees(use, case[0], case[1])
		s.me().echo = 30
		s.me().echo_x = s.me().x
		s.me().echo_z = s.me().z
		var word: int = use.follow()
		t.equal([word >= 0, use._mind.hands.busy()], [true, case[2] == 1],
				"a strike is begun only at one up and in the copy's reach: %s %d" % [case[1], case[0]])


func _flying(t: Check) -> void:
	var use: EchoUse = _use()
	_sees(use, 15000, "launched")
	s.me().echo = 30
	s.me().echo_x = s.me().x
	s.me().echo_z = s.me().z
	t.equal([use.follow(), use._mind.hands.busy()], [0, false], "one still flying is waited for")


func _through(t: Check) -> void:
	s.apart(15000)
	s.me().energy = s.full()
	var computer := Computer.new(s.k.rules, "hard", 7, 0)
	computer.mind.level = computer.mind.level.duplicate()
	computer.mind.level.echo_percent = 100
	computer.mind.level.energy_percent = 0
	s.foe().action = "fall"
	s.foe().action_tick = 1
	var cast: bool = false
	var repeated: bool = false
	for tick: int in 130:
		s.hold(computer.word(s.k.state))
		cast = cast or s.me().action == "stone_echo"
		repeated = repeated or s.me().echo_move != ""
	t.equal([cast, repeated], [true, true], "it casts over a fallen opponent and strikes for the copy")


# A level that always guards, at the right height, and never steps aside.
func _guards() -> Dictionary:
	var level: Dictionary = Levels.of("hard").duplicate()
	level.sidestep_percent = 0
	level.defend_percent = 100
	level.right_guard_percent = 100
	level.reaction_ticks = 0
	return level


# His copy, standing at the opponent, striking with this.
func _striking(name: String) -> void:
	s.me().echo = 40
	s.me().echo_x = s.foe().x
	s.me().echo_z = s.foe().z
	s.me().echo_move = name
	s.me().echo_tick = 2


# Every strike is decided on afresh, even with no look in between that saw none.
func _next_strike(t: Check) -> void:
	s.apart(Echoes.NEAR)
	var mind := Mind.new(s.k.rules, _guards(), 7, 1 - s.who)
	var use := EchoUse.new(mind)
	var words: Array[int] = []
	for case: Array in [["Low Swipe", 100], ["Lazy Swing", 200]]:
		_striking(case[0])
		s.k.state.tick = case[1]
		mind.look(s.k.state)
		words.append(use.answer())
	t.equal(words, [InputWord.GUARD | InputWord.DOWN, InputWord.GUARD],
			"the second strike is guarded at its own height")


# Waiting to deflect a far shot does not leave the copy's strike unanswered.
func _shot_and_copy(t: Check) -> void:
	s.apart(Echoes.FAR)
	_striking("Lazy Swing")
	# A shot some ten ticks short of the computer: too far off to press against yet.
	s.k.state.tick = 100
	var toward: int = signi(s.foe().x - s.me().x)
	s.k.state.projectiles = [{"who": s.who, "x": s.foe().x - toward * 18000, "y": 0,
			"z": s.foe().z, "vx": toward * 1500, "vz": 0}]
	var computer := Computer.new(s.k.rules, "hard", 7, 1 - s.who)
	computer.mind.level = _guards()
	computer.mind.level.energy_percent = 100
	computer.mind.level.deflect_percent = 100
	var word: int = computer.word(s.k.state)
	t.equal(computer._energy.answer_shot(), 0, "a shot is being waited for")
	t.ok(word & InputWord.GUARD != 0, "the copy's strike is guarded: %d" % word)


func _input(t: Check) -> void:
	var block: Dictionary = {"input": "toward E", "cost": 1, "cast_ticks": 20, "rest_ticks": 20,
			"hop_cm": 100, "last_ticks": 90, "delay_ticks": 20, "damage_percent": 50}
	t.equal(StanceLoader.read({"stone_echo": block}, {}, {}), "stone_echo: input must be away E",
			"the one input the computer casts with")
