# Perch: how it is entered and left, what passes under it, what strikes the
# staff, and the three moves made from the top.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Stance := preload("res://tests/stance_kit.gd")
const Perch := preload("res://sim/perch.gd")
const InputWord := preload("res://sim/input_word.gd")
const StateHash := preload("res://session/state_hash.gd")
const Kit := preload("res://tests/sim_kit.gd")


func run(t: Check) -> void:
	for place: int in 2:
		_entry(t, place)
		_leaving(t, place)
	_reached(t)
	_from_tick_ten(t)
	_throws_and_bodies(t)
	_hop_is_open(t)
	_moves(t)
	_dive(t)
	_rewinds(t)


func _entry(t: Check, place: int) -> void:
	var s := Stance.new("itsuki", place)
	s.apart(30000)
	s.hold(s.away() | Stance.K)
	t.equal([s.me().action, s.me().action_tick, s.me().attack], [Perch.ACTION, 1, ""],
			"away K climbs, player %d" % place)
	s.hold(0, 0, 8)
	t.ok(not Perch.is_up(s.me(), s.k.rules), "not yet up on tick 9")
	s.hold(0)
	t.ok(Perch.is_up(s.me(), s.k.rules), "up from tick 10")
	s.apart(30000)
	s.hold(Stance.K)
	t.equal(s.me().attack, "Scratch", "a plain K still scratches")


# He hops off by himself after 150 ticks, or on Guard or Jump; nothing else
# pressed up there does anything, then or afterwards.
func _leaving(t: Check, place: int) -> void:
	var s := Stance.new("itsuki", place)
	s.apart(30000)
	s.climb()
	s.hold(0, 0, 150)
	t.equal(s.me().action, Perch.ACTION, "still there after 150 ticks on top")
	s.hold(0)
	t.equal([s.me().action, s.me().perch], [Perch.HOP, 0], "then he hops off")
	s.hold(0, 0, 9)
	t.equal(s.me().action, Perch.HOP, "the hop takes ten ticks")
	s.hold(0)
	t.equal(s.me().action, "idle", "and leaves him free")
	for word: int in [InputWord.GUARD, InputWord.JUMP]:
		s.apart(30000)
		s.climb()
		s.hold(word)
		t.equal(s.me().action, Perch.HOP, "Guard or Jump hops off: %d" % word)
		s.hold(0, 0, 20)
		t.equal([s.me().action, s.me().y], ["idle", 0], "and no jump follows")
	s.apart(30000)
	s.climb()
	s.me().energy = 30000
	for word: int in [Stance.E, InputWord.ULTIMATE, InputWord.THROW]:
		s.hold(word)
		s.hold(0, 0, 2)
		t.equal([s.me().action, s.me().attack, s.me().energy], [Perch.ACTION, "", 30000],
				"nothing comes of %d up there" % word)
	s.hold(Stance.E)
	s.hold(0, 0, 8)
	s.hold(InputWord.GUARD)
	s.hold(0, 0, 20)
	t.equal([s.me().action, s.me().attack, s.me().shot], ["idle", "", 0],
			"a press made on top long before does not come out on the ground")


# Every one of an opponent's grounded moves, against Shihou standing and perched.
func _reached(t: Check) -> void:
	for place: int in 2:
		var s := Stance.new("itsuki", place)
		var theirs: Dictionary = s.k.rules.fighters[1 - place].moves
		var struck: int = 0
		var passed: int = 0
		for name: String in theirs:
			var move: Dictionary = theirs[name]
			if move.direction == "air" or int(move.string) > 1:
				continue
			var far: int = 20000 if move.kind in ["projectile", "beam"] \
					else clampi(int(move.reach) - 2000, 8000, 30000)
			var lost: Array[int] = []
			for up: bool in [false, true]:
				s.apart(far)
				if up:
					s.climb()
				s.attack(name)
				var health: int = s.me().health
				var downed: bool = false
				for i: int in 120:
					s.hold(0)
					downed = downed or s.me().action == "fall"
					if int(s.me().health) < health:
						break
				lost.append(health - int(s.me().health))
				if up and lost[1] > 0 and move.ultimate == 0:
					s.run_out(20)
					t.ok(s.me().action in ["fall", "lie"] and int(s.me().perch) == 0,
							"%s knocks him off the staff, not %s" % [name, s.me().action])
			if lost[0] == 0:
				continue
			if Perch.misses(move):
				passed += 1
				t.equal(lost[1], 0, name + " passes under him")
			else:
				struck += 1
				t.ok(lost[1] > 0, name + " strikes the staff")
		t.ok(passed >= 8 and struck >= 8, "both kinds were tried: %d pass, %d strike"
				% [passed, struck])


# The climb is open to anything until its tenth tick. Heel is a high kick.
func _from_tick_ten(t: Check) -> void:
	var s := Stance.new()
	var start: int = s.k.rules.fighters[1].moves["Heel"].start
	for case: Array in [[9, true], [10, false]]:
		s.apart(9000)
		s.attack("Heel")
		s.hold(0, 0, start - int(case[0]) - 1)
		s.hold(s.away() | Stance.K)
		var health: int = s.me().health
		s.hold(0, 0, 30)
		t.equal(int(s.me().health) < health, case[1], "a high kick on climb tick %d" % case[0])


func _throws_and_bodies(t: Check) -> void:
	for place: int in 2:
		var s := Stance.new("itsuki", place)
		for up: bool in [false, true]:
			s.apart(8000)
			if up:
				s.climb()
			s.hold(0, InputWord.THROW)
			s.hold(0, 0, 30)
			t.equal(s.me().health == 1000, up, "a Throw takes him only off the staff")
		s.apart(12000)
		s.climb()
		s.hold(0, Kit.L if int(s.foe().side) < 0 else Kit.R, 90)
		var gap: int = absi(int(s.foe().x) - int(s.me().x))
		t.ok(gap >= 6999, "a body cannot walk through the foot of the staff: %d" % gap)


func _hop_is_open(t: Check) -> void:
	var s := Stance.new()
	s.apart(9000)
	s.climb()
	s.attack("Heel")
	s.hold(0, 0, int(s.k.rules.fighters[1].moves["Heel"].start) - 4)
	s.hold(InputWord.GUARD)
	s.hold(0, 0, 8)
	t.ok(int(s.me().health) < 1000, "a high kick hits him on the way down")


# Circling Kick keeps him up and the clock runs on; the other two bring him down
# as they strike.
func _moves(t: Check) -> void:
	var s := Stance.new()
	s.apart(20000)
	s.climb()
	s.hold(Stance.H)
	s.run_out(60)
	t.ok(int(s.foe().health) < 1000, "Circling Kick reaches")
	s.apart(40000)
	s.climb()
	s.hold(Stance.H)
	t.equal([s.me().attack, s.me().action], ["Circling Kick", "attack"], "H up there")
	s.run_out(60)
	t.equal([s.me().action, s.me().attack], [Perch.ACTION, ""], "and he is still up there")
	s.run_out(150 - 60 - 2)
	t.equal(s.me().action, Perch.ACTION, "the kick did not restart the clock")
	s.run_out(2)
	t.equal(s.me().action, Perch.HOP, "it ran on")
	s.apart(40000)
	s.climb()
	s.hold(0, 0, 135)
	s.hold(Stance.H)
	s.run_out(16 + 4 + 18 - 2)
	t.equal(s.me().attack, "Circling Kick", "a kick begun late is finished")
	s.run_out(3)
	t.equal(s.me().action, Perch.HOP, "and then he hops off")
	for case: Array in [[Stance.V, "Felled Tree"], [Stance.K, "Dive Kick"]]:
		var name: String = case[1]
		var move: Dictionary = s.moves()[name]
		s.apart(40000)
		s.climb()
		s.hold(int(case[0]))
		s.hold(0, 0, int(move.start) - 2)
		t.ok(s.me().attack == name and Perch.is_up(s.me(), s.k.rules),
				name + ": up there until it strikes")
		s.hold(0)
		t.ok(not Perch.is_up(s.me(), s.k.rules), name + ": down as it strikes")
		s.run_out(60)
		t.equal([s.me().action, s.me().perch], ["idle", 0], name + " ends on the ground")
	s.apart(20000)
	s.climb()
	s.attack("Ankle Tap")
	s.k.place(1, int(s.me().x) + 9000, 0)
	s.hold(Stance.V)
	s.run_out(30)
	# Felled Tree leaves the staff of itself, so the blow has to be seen to land.
	t.ok(int(s.me().health) < 1000 and s.me().action in ["fall", "lie"] and s.me().perch == 0,
			"a low knocks him off while he starts a move up there: %s" % s.me().action)


# Dive Kick's sole reaches 220 cm from the foot of the staff, travel included.
func _dive(t: Check) -> void:
	for case: Array in [[22000 + 3500 - 300, true], [22000 + 3500 + 300, false]]:
		var s := Stance.new()
		s.apart(case[0])
		s.climb()
		var from: int = s.me().x
		s.hold(Stance.K)
		s.run_out(60)
		t.equal(int(s.foe().health) < 1000, case[1], "Dive Kick from %d" % case[0])
		if not case[1]:
			t.equal(int(s.me().x) - from, 13000, "he travels 130 cm")
	var near := Stance.new()
	near.apart(9000)
	near.climb()
	near.hold(Stance.K)
	var closest: int = 100000
	for i: int in 60:
		near.hold(0)
		closest = mini(closest, absi(int(near.foe().x) - int(near.me().x)))
	t.ok(closest >= 6999, "he does not end inside the opponent: %d" % closest)
	# Nor with the other's back to the wall, from far and from near.
	for gap: int in [9000, 16000, 22000]:
		var walled := Stance.new()
		walled.apart(gap)
		var shift: int = int(walled.k.rules.arena.radius) - int(walled.k.rules.movement.body_radius) \
				- int(walled.foe().x)
		walled.me().x += shift
		walled.foe().x += shift
		walled.climb()
		walled.hold(Stance.K)
		closest = 100000
		for i: int in 60:
			walled.hold(0)
			closest = mini(closest, absi(int(walled.foe().x) - int(walled.me().x)))
		t.ok(closest >= 6999, "nor at the wall, from %d: %d" % [gap, closest])


func _rewinds(t: Check) -> void:
	var s := Stance.new()
	s.apart(20000)
	var words: Array = [s.away() | Stance.K]
	for i: int in 20:
		words.append(0)
	words.append(Stance.H)
	for i: int in 60:
		words.append(0)
	words.append(InputWord.GUARD)
	for i: int in 20:
		words.append(0)
	var saved: Array = []
	var trail: Array[int] = []
	for word: int in words:
		saved.append(s.k.state.duplicate(true))
		s.hold(word)
		trail.append(StateHash.of(s.k.state))
	var seen: Array = saved.map(func(state: Dictionary) -> String: return state.fighters[0].action)
	for case: Array in [[Perch.ACTION, 0], ["attack", 3], [Perch.HOP, 2]]:
		var first: int = seen.find(case[0])
		var from: int = first + int(case[1])
		var inside: bool = first >= 0 and from < seen.size() and seen[from] == case[0]
		t.ok(inside, "the rewind starts inside %s" % case[0])
		if not inside:
			continue
		s.k.state = (saved[from] as Dictionary).duplicate(true)
		for i: int in range(from, words.size()):
			s.hold(words[i])
			if StateHash.of(s.k.state) != trail[i]:
				t.ok(false, "replayed from %d, tick %d differs" % [from, i])
				break
