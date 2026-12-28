# Shihou's pebble, pillar and Ultimate with real inputs, from both sides.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Energy := preload("res://sim/energy.gd")
const Computers := preload("res://tests/computer_kit.gd")
const Practice := preload("res://modes/practice_match.gd")

const E: int = InputWord.ENERGY
const U: int = InputWord.ULTIMATE
const PEBBLE: String = "Spat Pebble"
const PILLAR: String = "Jade Pillar"
const MOUNTAIN: String = "Five Finger Mountain"
## Body radius, in units: a lane is touched from its end plus this.
const RADIUS: int = 3500

var k := Kit.new(["shihou", "shihou"])
## Who presses, 0 or 1.
var who: int = 0


func run(t: Check) -> void:
	_page(t)
	for player: int in 2:
		who = player
		_pebble(t)
		_pillar(t)
		_first_strike(t)
		_scene(t)
		_away(t)
	_rewind(t)
	_sidestep(t)
	_computer(t)
	_says_so(t)


func _move(name: String) -> Dictionary:
	return k.rules.fighters[0].moves[name]


# This far apart along x, with a full bar for both.
func _start(distance: int, at_wall: bool = false) -> void:
	k.reset()
	var far: int = int(k.rules.arena.radius) - RADIUS if at_wall else distance >> 1
	var side: int = -1 if who == 0 else 1
	k.place(1 - who, -side * far, 0)
	k.place(who, -side * far + side * distance, 0)
	for i: int in 2:
		k.fighter(i).energy = Energy.full(k.rules.combat)


func _hold(mine: int, theirs: int = 0, ticks: int = 1) -> void:
	k.hold(mine if who == 0 else theirs, theirs if who == 0 else mine, ticks)


func _toward() -> int:
	return Kit.R if who == 0 else Kit.L


func _back() -> int:
	return Kit.L if who == 0 else Kit.R


func _events(kind: String) -> Array:
	return k.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


func _health() -> int:
	return k.fighter(1 - who).health


func _page(t: Check) -> void:
	var pebble: Dictionary = _move(PEBBLE)
	t.equal([pebble.kind, pebble.start, pebble.rest, pebble.damage, pebble.cost],
			["projectile", 22, 32, 40, 0], "the pebble as on his page")
	var pillar: Dictionary = _move(PILLAR)
	t.equal([pillar.kind, pillar.start, pillar.live, pillar.rest, pillar.damage, pillar.cost,
			pillar.reach, pillar.cover * 2], ["beam", 34, 10, 48, 170, 100, 120000, 3000],
			"the pillar: 30 cm wide, its end 12 m from him")
	var mountain: Dictionary = _move(MOUNTAIN)
	t.equal([mountain.kind, mountain.height, mountain.start, mountain.live, mountain.rest,
			mountain.reach, mountain.cover, mountain.travel, mountain.scene, mountain.damage,
			mountain.cost, mountain.on_hit],
			["vertical", "mid", 24, 3, 30, 22000, 3000, 10000, 330, 400, 300, "knockdown"],
			"Five Finger Mountain")
	t.equal(mountain.block_stun - (mountain.live - 1 + mountain.rest), -20, "-20 when blocked")


func _pebble(t: Check) -> void:
	var move: Dictionary = _move(PEBBLE)
	_start(40000)
	_hold(E)
	t.equal(k.fighter(who).attack, PEBBLE, "Energy spits a pebble, for side %d" % who)
	_hold(0, 0, move.start)
	t.equal([k.state.projectiles.size(), k.fighter(who).energy], [1, 300], "it flies, and is free")
	_hold(0, 0, 60)
	t.equal(1000 - _health(), 40, "and takes 40")
	_start(40000)
	_hold(E)
	_hold(0, Kit.G, 90)
	t.equal([_events("block").size(), 1000 - _health()], [1, 4], "a guard lets a tenth through")
	# A jump goes over it.
	_start(40000)
	_hold(E)
	_hold(0, 0, move.start)
	for i: int in 60:
		var shot: Array = k.state.projectiles
		var near: bool = not shot.is_empty() \
				and absi(int(shot[0].x) - int(k.fighter(1 - who).x)) < 20000
		_hold(0, Kit.J if near else 0)
	t.equal(1000 - _health(), 0, "a jump clears it")
	# Only a Deflect answers it, and costs the spitter nothing more.
	var deflected: int = 0
	for ticks: int in range(20, 60):
		_start(40000)
		_hold(E)
		_hold(0, 0, ticks)
		_hold(0, _back() | Kit.G)
		_hold(0, 0, 60)
		if _events("shot_deflected").size() > 0:
			deflected = maxi(deflected, _events("shot_deflected").size())
			t.equal([k.fighter(who).health, _health(), k.fighter(who).energy], [1000, 1000, 300],
					"a Deflect leaves both unhurt and his bar whole")
	t.equal(deflected, 1, "it can be Deflected")


func _pillar(t: Check) -> void:
	var move: Dictionary = _move(PILLAR)
	_start(60000)
	_hold(_toward() | E)
	t.equal([k.fighter(who).attack, k.fighter(who).energy], [PILLAR, 200], "it costs a segment")
	_hold(0, 0, move.start + move.live)
	t.equal(1000 - _health(), 170, "it takes 170, side %d" % who)
	for case: Array in [[120000 + RADIUS - 100, 170], [120000 + RADIUS + 100, 0]]:
		_start(case[0])
		_hold(_toward() | E)
		_hold(0, 0, 60)
		t.equal(1000 - _health(), case[1], "its end is 12 m from him: %d apart" % case[0])
	_start(60000)
	_hold(_toward() | E)
	_hold(0, Kit.G, 60)
	t.equal(1000 - _health(), 17, "a guard lets a tenth through")
	_start(60000)
	k.fighter(who).energy = 99
	_hold(_toward() | E)
	_hold(_toward() | E, 0, 10)
	t.equal([_events("no_energy").size(), k.fighter(who).attack], [1, ""],
			"without a segment nothing comes")


func _first_strike(t: Check) -> void:
	var move: Dictionary = _move(MOUNTAIN)
	var reach: int = move.travel + move.reach + RADIUS
	for case: Array in [[reach - 100, true], [reach + 100, false]]:
		_start(case[0])
		_hold(U)
		t.equal([k.fighter(who).attack, k.fighter(who).energy], [MOUNTAIN, 0], "it costs the bar")
		var high: int = 0
		for i: int in 60:
			_hold(0)
			high = maxi(high, k.fighter(who).y)
		t.equal(int(k.state.scene_left) > 0, case[1], "from %d apart, side %d" % [case[0], who])
		t.equal(high, 0, "in the rules he never leaves the ground")
	_start(20000)
	_hold(U)
	_hold(0, Kit.G, 80)
	t.equal([int(k.state.scene_left), 1000 - _health(), _events("block").size()], [0, 0, 1],
			"blocked it takes nothing")


func _scene(t: Check) -> void:
	var move: Dictionary = _move(MOUNTAIN)
	for at_wall: bool in [false, true]:
		_start(20000, at_wall)
		_hold(U)
		var waited: int = 0
		while int(k.state.scene_left) == 0 and waited < 60:
			_hold(0)
			waited += 1
		t.equal([waited + 1, k.state.scene_left], [move.start, 330], "the scene begins, wall %s" % at_wall)
		var clock: int = k.state.clock
		var held: Array = [k.fighter(0).x, k.fighter(1).x]
		_hold(Kit.R, Kit.L, 329)
		t.equal([k.state.clock, k.fighter(0).x, k.fighter(1).x, _health()],
				[clock, held[0], held[1], 1000], "held, with the clock stopped")
		_hold(0)
		t.equal([k.state.scene_left, 1000 - _health(), k.fighter(1 - who).action], [0, 400, "lie"],
				"it takes 400 as one hit")
		var named: Array = _events("hit").map(func(e: Dictionary) -> String: return e.move)
		t.equal(named, [MOUNTAIN], "reported once")


func _away(t: Check) -> void:
	for bar: int in [0, 300]:
		_start(30000)
		k.fighter(who).energy = bar
		_hold(_back() | E)
		_hold(0, 0, 5)
		t.equal([k.fighter(who).attack, k.fighter(who).energy, k.state.projectiles.size()],
				["", bar, 0], "away and Energy does nothing yet, side %d" % who)


# A copy taken in the middle of each move plays on as the first did.
func _rewind(t: Check) -> void:
	who = 0
	for case: Array in [[E, 40], [_toward() | E, 40], [U, 10], [U, 120]]:
		_start(20000 if case[0] == U else 40000)
		_hold(case[0])
		_hold(0, 0, case[1])
		var saved: Dictionary = k.state.duplicate(true)
		_hold(0, 0, 400)
		var first: int = hash(k.state)
		k.state = saved
		_hold(0, 0, 400)
		t.equal(hash(k.state), first, "rewound %d ticks into word %d" % [case[1], case[0]])


# A step to the side begun in time avoids the first strike; one begun late does
# not. Printed is the last tick of the move on which a press still works.
func _sidestep(t: Check) -> void:
	who = 0
	var latest: Array[int] = [-1, -1]
	for side: int in 2:
		for press: int in 24:
			_start(20000)
			_hold(U)
			_hold(0, 0, press)
			_hold(0, Kit.U if side == 0 else Kit.D, 60)
			if int(k.state.scene_left) == 0:
				latest[side] = press + 1
	t.ok(latest[0] >= 1 and latest[1] >= 1, "a sidestep avoids it")
	t.ok(latest[0] < 23 and latest[1] < 23, "but not one begun at the last moment")
	print("  Five Finger Mountain: a sidestep works pressed up to tick %d and %d of its 24." % latest)


func _computer(t: Check) -> void:
	var names: Array[String] = ["shihou", "itsuki"]
	var match_kit := Computers.new(names)
	var seen: Dictionary = {}
	for seed_value: int in 12:
		var log: Array = []
		match_kit.play(match_kit.computer("hard", seed_value * 2, 0),
				match_kit.computer("hard", seed_value * 2 + 1, 1), log)
		for words: Array in log:
			seen[int(words[0]) & (E | U)] = true
	t.ok(seen.has(E), "the computer uses his Energy")


func _says_so(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var practice := Practice.new()
	practice.fighters.assign(["shihou", "itsuki"])
	tree.root.add_child(practice)
	var side: int = practice.session.state.fighters[0].side
	var away: int = InputWord.LEFT if side > 0 else InputWord.RIGHT
	practice.step([away | E, 0])
	t.equal(practice.status_text(), "Away and Energy does nothing yet", "Free Practice says why")
	t.equal(practice.session.state.fighters[0].attack, "", "and nothing came")
	tree.root.remove_child(practice)
	practice.queue_free()
