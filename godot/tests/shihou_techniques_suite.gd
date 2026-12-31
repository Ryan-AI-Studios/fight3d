# Stone Rhythm, Root and Branch with its cut into Perch, and False Step.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Stance := preload("res://tests/stance_kit.gd")
const Attacks := preload("res://sim/attacks.gd")
const Perch := preload("res://sim/perch.gd")
const FalseStep := preload("res://sim/false_step.gd")
const InputWord := preload("res://sim/input_word.gd")
const StateHash := preload("res://session/state_hash.gd")
const Kit := preload("res://tests/sim_kit.gd")


func run(t: Check) -> void:
	_rhythm(t)
	_branch(t)
	_cut(t)
	_combo(t)
	_step(t)
	_step_edges(t)
	_rewinds(t)


# Pokes, then presses V once: at > 0 is that unfrozen tick after contact, at < 0
# that tick of the freeze counted back from its end, and 0 before contact.
# Returns the last move.
func _second(t: Check, place: int, at: int, guard: bool, freeze: int = -1) -> String:
	var s := Stance.new("itsuki", place)
	s.apart(20000)
	if freeze >= 0:
		for key: String in ["freeze_light", "freeze_block", "freeze_heavy"]:
			s.k.rules.combat[key] = freeze
	var dummy: int = InputWord.GUARD if guard else 0
	s.hold(s.toward() | Stance.V, dummy)
	if at == 0:
		s.hold(0, dummy, 8)
		s.hold(Stance.V, dummy)
	var waited: int = 0
	while int(s.me().hit) == 0 and waited < 40:
		s.hold(0, dummy)
		waited += 1
	t.equal([s.me().hit, s.foe().health < 1000], [1, not guard], "the poke reaches")
	if at < 0:
		s.hold(0, dummy, int(s.k.state.freeze) + at)
		s.hold(Stance.V, dummy)
	s.hold(0, dummy, int(s.k.state.freeze))
	if at > 0:
		s.hold(0, dummy, at - 1)
		s.hold(Stance.V, dummy)
	var last: String = s.me().attack
	for i: int in 30:
		s.hold(0, dummy)
		if s.me().attack != "":
			last = s.me().attack
	return last


func _rhythm(t: Check) -> void:
	for place: int in 2:
		for guard: bool in [false, true]:
			for case: Array in [[1, "Stone Rhythm"], [3, "Stone Rhythm"], [4, "Stone Poke"],
					[-1, "Stone Rhythm"], [-3, "Stone Rhythm"], [-4, "Stone Poke"], [0, "Stone Poke"]]:
				t.equal(_second(t, place, case[0], guard), case[1],
						"V at %d around contact, guard %s" % [case[0], guard])
			# A freeze shorter than the window counts whole.
			t.equal(_second(t, place, -2, guard, 2), "Stone Rhythm",
					"first tick of a two tick freeze, guard %s" % guard)
	var move: Dictionary = Stance.new().moves()["Stone Rhythm"]
	t.equal(move.block_stun - (move.live - 1 + move.rest), 2, "+2 on block")
	var s := Stance.new()
	s.apart(60000)
	s.hold(s.toward() | Stance.V)
	s.hold(0, 0, 20)
	s.hold(Stance.V)
	var seconds: int = 0
	for i: int in 40:
		s.hold(0)
		seconds += int(s.me().attack == "Stone Rhythm")
	t.equal([seconds, s.me().attack, s.me().action], [0, "", "idle"],
			"a poke that misses has no second")


func _branch(t: Check) -> void:
	for place: int in 2:
		var s := Stance.new("itsuki", place)
		for case: Array in [[true, "Root and Branch"], [false, "Stone Poke"]]:
			s.apart(20000)
			if case[0]:
				s.hold(Kit.D)
			s.hold(s.toward() | Stance.V)
			t.equal(s.me().attack, case[1], "down first %s" % case[0])
	var move: Dictionary = Stance.new().moves()["Root and Branch"]
	t.equal([move.height, move.kind, move.on_hit, move.block_stun - (move.live - 1 + move.rest)],
			["low", "vertical", "launch", -20], "a low launcher, punishable")


# Down, toward V, then away K on the given unfrozen tick after contact.
func _branched(s: Stance, distance: int, dummy: int) -> bool:
	s.apart(distance)
	s.hold(Kit.D, dummy)
	s.hold(s.toward() | Stance.V, dummy)
	for i: int in 40:
		if int(s.me().hit) != 0:
			return true
		s.hold(0, dummy)
	return false


func _cut(t: Check) -> void:
	for case: Array in [[0, true], [InputWord.GUARD | Kit.D, false]]:
		var s := Stance.new()
		t.ok(_branched(s, 18000, case[0]), "Root and Branch reaches")
		s.hold(0, case[0], int(s.k.state.freeze) + 6)
		s.hold(s.away() | Stance.K, case[0])
		s.hold(0, case[0])
		t.equal(s.me().action == Perch.ACTION, case[1], "away K cuts it short, on a hit only")
	var whiff := Stance.new()
	whiff.apart(60000)
	whiff.hold(Kit.D)
	whiff.hold(whiff.toward() | Stance.V)
	whiff.hold(0, 0, 30)
	whiff.hold(whiff.away() | Stance.K)
	whiff.hold(0, 0, 3)
	t.equal(whiff.me().attack, "Root and Branch", "nothing cuts a miss short")


# The page's combo, over every timing of both presses: how many ticks in a row
# Dive Kick may be pressed on, for the best and the worst tick of away K. place
# is where the two stand along x.
func _room(opponent: String, place: int) -> Array[int]:
	var s := Stance.new(opponent)
	var best: int = 0
	var worst: int = 1000
	for cut: int in range(14, 19):
		_branched(s, 18000, 0)
		var shift: int = place - int(s.foe().x)
		s.k.place(0, int(s.me().x) + shift, 0)
		s.k.place(1, int(s.foe().x) + shift, 0)
		s.hold(0, 0, int(s.k.state.freeze) + cut - 1)
		s.hold(s.away() | Stance.K)
		s.hold(0, 0, 13)
		var saved: Dictionary = s.k.state.duplicate(true)
		var run: int = 0
		var longest: int = 0
		for delay: int in 30:
			s.k.state = saved.duplicate(true)
			# The other guards as soon as it can: only a true combo counts.
			s.hold(0, InputWord.GUARD, delay)
			var health: int = s.foe().health
			s.hold(Stance.K, InputWord.GUARD)
			s.hold(0, InputWord.GUARD, 60)
			run = run + 1 if int(s.foe().health) < health else 0
			longest = maxi(longest, run)
		best = maxi(best, longest)
		worst = mini(worst, longest)
	return [worst, best]


func _combo(t: Check) -> void:
	for opponent: String in ["itsuki", "shihou"]:
		for place: int in [0, 86500, -60000]:
			var room: Array[int] = _room(opponent, place)
			print("  Root and Branch combo on %s at %d: room %d to %d ticks"
					% [opponent, place, room[0], room[1]])
			t.ok(room[0] >= 4, "four ticks of room on %s at %d: %d" % [opponent, place, room[0]])


func _step(t: Check) -> void:
	for place: int in 2:
		var s := Stance.new("itsuki", place)
		s.apart(16000)
		s.hold(Kit.D)
		s.hold(s.toward() | Stance.K)
		t.equal([s.me().action, s.me().attack], [FalseStep.ACTION, ""], "down, toward K rolls")
		var closest: int = 100000
		for i: int in 23:
			s.hold(0)
			closest = mini(closest, _gap(s))
		t.equal(s.me().action, FalseStep.ACTION, "for 24 ticks")
		s.hold(0)
		t.equal([s.me().action, s.me().health], ["idle", 1000], "and ends free")
		t.ok(closest >= 6900 and _gap(s) <= 7200, "round, never through, to their side: %d %d"
				% [closest, _gap(s)])
		# His left as he started, whichever side of the screen that is.
		# His left is up the screen (-z) facing right, and down it facing left.
		var aside: int = (int(s.me().z) - int(s.foe().z)) * (-1 if place == 0 else 1)
		t.ok(aside > 6500, "on his left, player %d: %d" % [place, aside])
		s.apart(60000)
		var from: Array = [s.me().x, s.me().z]
		s.hold(Kit.D)
		s.hold(s.toward() | Stance.K)
		s.hold(0, 0, 25)
		var dx: int = int(s.me().x) - int(from[0])
		var dz: int = int(s.me().z) - int(from[1])
		var gone: int = int(sqrt(float(dx * dx + dz * dz)))
		t.ok(gone > 24000 and gone < 26000, "250 cm at the most: %d" % gone)
		s.apart(16000)
		s.hold(Kit.D)
		s.hold(s.toward() | Stance.K)
		s.hold(Stance.K, 0, 24)
		t.equal([s.me().action, s.me().action_tick], [Perch.ACTION, 1], "Kick held: Perch")
	var hit := Stance.new()
	hit.apart(12000)
	hit.hold(Kit.D)
	hit.hold(hit.toward() | Stance.K)
	hit.attack("Heel")
	hit.hold(0, 0, 30)
	t.ok(int(hit.me().health) < 1000, "a kick hits him as he rolls")


func _gap(s: Stance) -> int:
	var dx: int = int(s.me().x) - int(s.foe().x)
	var dz: int = int(s.me().z) - int(s.foe().z)
	return int(sqrt(float(dx * dx + dz * dz)))


func _step_edges(t: Check) -> void:
	var s := Stance.new()
	# The dummy's back near the wall on his left: the roll goes the other way.
	for wall: int in [1, -1]:
		s.apart(14000)
		# Facing +x his left is -z, so for the wall at +z he stands facing -x.
		s.k.place(0, wall * 7000, wall * 82000)
		s.k.place(1, -wall * 7000, wall * 82000)
		# A tick for him to see which way he faces now.
		s.hold(0)
		s.hold(Kit.D)
		s.hold(s.toward() | Stance.K)
		s.hold(0, 0, 25)
		var aside: int = (int(s.me().z) - int(s.foe().z)) * wall
		t.ok(absi(int(s.me().z)) < 82000 and aside < -6500,
				"round the other side of him from the wall at %d: %d" % [wall, s.me().z])


func _rewinds(t: Check) -> void:
	var s := Stance.new()
	# The roll ends close in, where Vertical would give the Stub.
	s.k.rules.fighters[0].close = {}
	s.apart(20000)
	var words: Array = []
	var add: Callable = func(word: int, count: int) -> void:
		for i: int in count:
			words.append(word)
	add.call(Kit.D, 1)
	add.call(Kit.R | Stance.K, 1)
	add.call(0, 40)
	add.call(Stance.V, 14)
	add.call(0, 70)
	add.call(Kit.R | Stance.V, 1)
	add.call(0, 30)
	add.call(Stance.V, 1)
	add.call(0, 40)
	var saved: Array = []
	var trail: Array[int] = []
	for word: int in words:
		saved.append(s.k.state.duplicate(true))
		s.hold(word)
		trail.append(StateHash.of(s.k.state))
	var places: Dictionary = {}
	for i: int in saved.size():
		var fighter: Dictionary = saved[i].fighters[0]
		if fighter.action == FalseStep.ACTION and int(fighter.action_tick) == 12:
			places["roll"] = i
		if int(fighter.long) != 0 and int(fighter.attack_tick) == 15:
			places["long"] = i
		if int(fighter.rhythm) == 2:
			places["rhythm"] = i
	t.equal(places.size(), 3, "the script rolls, grows the staff and times a poke: %s" % [places])
	for name: String in places:
		var from: int = places[name]
		s.k.state = (saved[from] as Dictionary).duplicate(true)
		for i: int in range(from, words.size()):
			s.hold(words[i])
			if StateHash.of(s.k.state) != trail[i]:
				t.ok(false, "replayed from the %s, tick %d differs" % [name, i])
				break
