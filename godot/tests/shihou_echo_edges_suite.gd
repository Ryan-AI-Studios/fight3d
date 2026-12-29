# Stone Echo at its edges: what it leaves alone, the last tick, the wall, the
# round's end, the combo, and rewinds at every tick of it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Echoes := preload("res://tests/echo_kit.gd")
const Match := preload("res://sim/match.gd")
const Rounds := preload("res://sim/rounds.gd")
const InputWord := preload("res://sim/input_word.gd")
const Contacts := preload("res://view/match_contacts.gd")
const Units := preload("res://view/units.gd")

const H: int = InputWord.HORIZONTAL
const V: int = InputWord.VERTICAL
const E: int = InputWord.ENERGY
const NEAR: int = Echoes.NEAR
const FAR: int = Echoes.FAR

var s: Echoes


func run(t: Check) -> void:
	for place: int in 2:
		s = Echoes.new("itsuki", place)
		_not_repeated(t)
		_late(t)
		_long(t)
		_edge(t)
		_round(t)
		_combo(t)
		_rewound(t)
		_spent_press(t)
		_spark(t)
		_chase(t)
		_no_knockdown(t)
		_both(t)


func _not_repeated(t: Check) -> void:
	for case: Array in [[E, 0], [InputWord.THROW, 0], [InputWord.JUMP, H]]:
		s.stand()
		s.hold(int(case[0]))
		if int(case[1]) != 0:
			s.run_out(8)
			s.hold(int(case[1]))
			t.ok(s.me().attack != "", "an air attack came")
		elif int(case[0]) == E:
			t.equal(s.me().attack, "Spat Pebble", "an Energy attack came")
		else:
			t.equal(s.me().action, "throw", "a Throw came")
		s.run_out(3)
		t.equal(s.me().echo_move, "", "Energy, Throws and air attacks are not repeated")
	s.stand()
	s.climb()
	s.hold(H)
	t.equal([s.me().attack, s.me().echo_move], ["Circling Kick", ""], "nor a move from Perch")
	s.apart(NEAR)
	s.me().energy = s.full()
	s.cast_now()
	s.run_out(40)
	s.me().energy = s.full()
	s.hold(InputWord.ULTIMATE)
	s.run_out(40)
	t.ok(int(s.k.state.scene_left) > 0, "the Ultimate lands")
	t.equal(s.me().echo, 0, "the copy is gone in its scene")


# Begun on the last tick the copy stands, the repeat still finishes.
func _late(t: Check) -> void:
	s.stand()
	var full: int = s.foe().health
	s.run_out(89 - int(s.me().echo))
	s.hold(H)
	t.equal([s.me().echo, s.me().echo_move], [90, "Lazy Swing"], "taken up on its last tick")
	s.run_out(60)
	t.ok(int(s.foe().health) < full and int(s.me().echo) == 0, "and it strikes, then goes")
	s.stand()
	s.run_out(90 - int(s.me().echo))
	s.hold(H)
	t.equal([s.me().echo, s.me().echo_move], [0, ""], "a tick later there is no copy")


func _long(t: Check) -> void:
	# Out of the short staff's reach, within the long one's.
	s.stand(26000)
	var full: int = s.foe().health
	s.hold(H, 0, 12)
	s.run_out(60)
	t.ok(int(s.foe().health) < full, "a staff drawn out is drawn out for the copy too")
	s.stand(26000)
	s.hold(H)
	s.run_out(70)
	t.equal(s.foe().health, full, "and one that was not is not")
	# The copy looks for the drawn out staff while it waits. A strike that could be
	# over within that wait could be followed by a second one, taken for the first.
	var delay: int = int(s.k.rules.fighters[s.who].stone_echo.delay_ticks)
	for name: String in s.moves():
		if s.moves()[name].kind in ["horizontal", "vertical", "kick"] \
				and not s.moves()[name].direction in ["air", "perch"]:
			t.ok(int(s.moves()[name].total) > delay, "%s outlasts the copy's wait" % name)


func _edge(t: Check) -> void:
	var inside: int = int(s.k.rules.arena.radius) - int(s.k.rules.movement.body_radius)
	s.apart(NEAR)
	var side: int = s.me().side
	s.k.place(s.who, side * (inside - NEAR), 0)
	s.k.place(1 - s.who, side * inside, 0)
	s.me().energy = s.full()
	s.cast_now()
	s.run_out(40)
	s.k.place(s.who, -side * 20000, 0)
	var full: int = s.foe().health
	s.hold(H)
	s.run_out(60)
	t.ok(int(s.foe().health) < full and absi(int(s.foe().x)) <= inside,
			"at the edge it hits and pushes nobody out")


func _round(t: Check) -> void:
	s.stand()
	s.foe().health = 1
	s.k.place(s.who, int(s.foe().x) - int(s.me().side) * NEAR, 0)
	s.hold(H)
	s.run_out(16)
	t.ok(s.k.state.phase != Rounds.FIGHT, "his own strike takes the round")
	t.equal(s.me().echo, 0, "and the copy is gone")
	s.run_out(60)
	t.equal(s.events("hit").size(), 1, "it never lands after that")


func _combo(t: Check) -> void:
	s.stand()
	var limit: int = s.k.rules.combat.combo_damage_limit
	s.hold(H)
	s.run_out(20 + int(s.moves()["Lazy Swing"].start) - 2)
	s.foe().combo_damage = limit - 5
	s.foe().combo_hits = 2
	s.foe().action = "stagger"
	s.foe().action_tick = 1
	s.foe().stun = 30
	var full: int = s.foe().health
	s.run_out(1)
	t.equal([full - int(s.foe().health), s.foe().combo_damage, s.foe().combo_hits], [5, limit, 3],
			"it counts in the combo and stops at the limit")


# Every tick from the cast to the crumble is played again from a saved state.
func _rewound(t: Check) -> void:
	s.apart(NEAR)
	s.me().energy = s.full()
	var words: Array = [[s.away() | E, 0]]
	for tick: int in 44:
		words.append([0, 0])
	words.append([H, 0])
	for tick: int in 60:
		words.append([0, InputWord.GUARD if tick > 30 else 0])
	var states: Array = [s.k.state.duplicate(true)]
	var told: Array = []
	for pair: Array in words:
		told.append(_play(s.k.state, pair))
		states.append(s.k.state.duplicate(true))
	t.ok(states.any(func(state: Dictionary) -> bool: return state.fighters[s.who].echo_tick > 0),
			"the copy struck in the match that is replayed")
	t.equal(s.me().echo, 0, "and is gone at its end")
	var wrong: int = 0
	for from: int in words.size():
		# Guessed wrong first, on another copy: nothing of the guess may remain.
		var guess: Dictionary = states[from].duplicate(true)
		for tick: int in 6:
			_play(guess, [H if tick == 0 else 0, V if tick == 1 else 0])
		var state: Dictionary = states[from].duplicate(true)
		for tick: int in range(from, mini(from + 8, words.size())):
			var events: Array = _play(state, words[tick])
			wrong += int(not Check.same(state, states[tick + 1])) + int(not Check.same(events, told[tick]))
	t.equal(wrong, 0, "a rewind at any tick replays the same")


# One tick with the two words given as Shihou's and the dummy's.
func _play(state: Dictionary, pair: Array) -> Array:
	var words: Array[int] = [0, 0]
	words[s.who] = pair[0]
	words[1 - s.who] = pair[1]
	return Match.advance(state, s.k.rules, words)


# A cast that cannot happen still takes its press.
func _spent_press(t: Check) -> void:
	s.stand()
	s.me().energy = s.full()
	s.hold(s.away() | E)
	t.equal([s.me().buffers[3], s.me().action != "stone_echo", int(s.me().energy) == s.full()],
			[0, true, true], "with a copy standing the press is spent and costs nothing")
	s.stand()
	s.me().energy = s.full()
	s.hold(s.away() | E | H)
	t.ok(s.me().attack != "", "and a strike pressed with it comes out")
	s.apart(FAR)
	s.run_out(100)
	s.me().energy = 0
	var refused: int = s.events("no_energy").size()
	s.hold(s.away() | E | H)
	t.equal([s.me().buffers[3], s.me().attack, s.events("no_energy").size() - refused],
			[0, "", 1], "short of Energy it says so, and nothing takes its place")


# The copy gone on the tick its blow lands, the spark is still where it stood.
func _spark(t: Check) -> void:
	s.stand()
	s.hold(H)
	var here: int = s.who
	var spot: Vector3 = Units.point(s.me().echo_x, 0, s.me().echo_z)
	# Off the line the fighters stand on, so that neither his own place nor the
	# cleared fields give the same side.
	spot = Units.point(s.foe().x, 0, NEAR)
	var gone: Array = [{"kind": "echo_gone", "who": here, "x": s.foe().x, "y": 0, "z": NEAR}]
	var state: Dictionary = s.k.state.duplicate(true)
	state.fighters[here].echo_x = 0
	state.fighters[here].echo_z = 0
	var swing: Dictionary = {"id": 1, "tick": 1, "kind": "hit", "who": here, "x": s.foe().x,
			"y": 0, "z": s.foe().z, "move": "Lazy Swing", "echo": true, "strength": 0}
	var drawn: Array = Contacts.read(gone + [swing], state, s.k.rules)
	var foe: Vector3 = Units.point(s.foe().x, 0, s.foe().z)
	var from_copy := Vector3(foe.x - spot.x, 0, foe.z - spot.z).normalized()
	t.ok(drawn.size() == 1 and (drawn[0].direction as Vector3).dot(from_copy) > 0.3,
			"a copy cleared as it struck still gives its own side")


# He steps after a launched opponent with a copy standing; the copy never moves.
func _chase(t: Check) -> void:
	s.stand()
	var spot: Array = [s.me().echo_x, s.me().echo_z]
	s.k.place(s.who, int(s.foe().x) - (1 if s.who == 0 else -1) * NEAR, 0)
	s.hold(s.away() | V)
	var moved: int = 0
	var stayed: bool = true
	var launched: bool = false
	var from: int = 0
	for i: int in 90:
		var follow: bool = s.foe().action == "launched"
		if follow and not launched:
			launched = true
		s.hold(H if launched and i % 2 == 0 else 0)
		if s.me().attack == "Lazy Swing":
			if int(s.me().attack_tick) == 1:
				from = s.me().x
			moved = maxi(moved, absi(int(s.me().x) - from))
		if int(s.me().echo) != 0:
			stayed = stayed and [s.me().echo_x, s.me().echo_z] == spot
	t.ok(launched and moved > 0, "his strike steps after the launched one: %d" % moved)
	t.ok(stayed, "the copy stands where it is")


# A blow that only staggers heavily on its own does so from the copy too.
func _no_knockdown(t: Check) -> void:
	s.stand()
	s.hold(InputWord.UP | V)
	var landed: bool = false
	for i: int in 100:
		s.run_out(1)
		landed = s.events("hit").any(func(e: Dictionary) -> bool: return e.get("echo", false))
		if landed:
			break
	t.equal([landed, s.foe().action], [true, "stagger"], "the copy staggers, it does not fell")


# His own Counter Hit and his copy's blow on one tick are drawn as two.
func _both(t: Check) -> void:
	s.stand()
	var here: int = s.who
	var events: Array = []
	for copy: bool in [false, true]:
		var event: Dictionary = {"id": 1, "tick": 1, "kind": "hit" if copy else "counter",
				"who": here, "x": s.foe().x, "y": 0, "z": s.foe().z, "move": "Lazy Swing",
				"strength": 0}
		if copy:
			event.echo = true
		events.append(event)
	t.equal(Contacts.read(events, s.k.state, s.k.rules).size(), 2, "both blows are drawn")
	# The copy's Counter Hit that launches.
	var theirs: Array = []
	for kind: String in ["counter", "hit", "launch"]:
		var event: Dictionary = events[1].duplicate()
		event.merge({"kind": kind, "move": "Skyhook"}, true)
		theirs.append(event)
	t.equal(Contacts.read(theirs, s.k.state, s.k.rules).size(), 1, "one spark for it")
