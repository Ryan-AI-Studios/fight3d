# Long Staff: which moves grow, by how much, and what holding does it.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Stance := preload("res://tests/stance_kit.gd")


func run(t: Check) -> void:
	_long_frames(t)
	_long_holding(t)
	_long_reach(t)


func _long_frames(t: Check) -> void:
	var s := Stance.new()
	var grown: Array[String] = []
	for name: String in s.moves():
		var move: Dictionary = s.moves()[name]
		if not move.has("long"):
			continue
		grown.append(name)
		var long: Dictionary = move.long
		t.equal([long.start - move.start, long.rest - move.rest, long.total - move.total,
				long.reach - move.reach, long.live, long.hit_stun, long.block_stun],
				[8, 8, 16, 7000, move.live, move.hit_stun, move.block_stun], name + " grown")
	grown.sort()
	var want: Array[String] = ["Double Drop", "Grass Sweep", "Lazy Swing", "Millwheel",
		"Monkey Leap", "Mountain Fall", "Other Way", "Pole Drop", "Root and Branch", "Skyhook",
		"Stone Poke", "Tail Feint", "Toe Crusher", "Tumbling Swing"]
	t.equal(grown, want, "the staff's moves grow, and no kick, air or Perch move")


# The button down on the move's tenth tick, and only then, draws it out.
func _long_holding(t: Check) -> void:
	for place: int in 2:
		var s := Stance.new("itsuki", place)
		for case: Array in [[9, 0], [10, 1], [30, 1]]:
			s.apart(60000)
			s.hold(Stance.H, 0, case[0])
			s.hold(0, 0, 12)
			t.equal([s.me().attack, s.me().long], ["Lazy Swing", case[1]], "H held %d ticks" % case[0])
		s.apart(60000)
		s.hold(Stance.H)
		s.hold(0, 0, 5)
		s.hold(Stance.H, 0, 8)
		t.equal(s.me().long, 1, "what counts is the button on tick ten")
		s.apart(60000)
		s.hold(Stance.V, 0, 30)
		t.equal([s.me().attack, s.me().long], ["Pole Drop", 1], "V grows a Vertical")
		s.apart(60000)
		s.hold(Stance.K, 0, 11)
		t.equal([s.me().attack, s.me().long], ["Scratch", 0], "a kick does not grow")
		# The next of a string is grown by its own press.
		for case: Array in [[1, 0], [30, 1]]:
			s.apart(60000)
			s.hold(Stance.H, 0, 14)
			s.hold(0, 0, 2)
			s.hold(Stance.H, 0, case[0])
			s.hold(0, 0, 40 - int(case[0]))
			t.equal([s.me().attack, s.me().long], ["Other Way", case[1]],
					"second swing held %d ticks" % case[0])


func _long_reach(t: Check) -> void:
	for case: Array in [[1, false], [30, true]]:
		var s := Stance.new()
		s.apart(23000 + 3500 + 3000)
		s.hold(Stance.V, 0, case[0])
		s.run_out(80)
		t.equal(int(s.foe().health) < 1000, case[1], "Pole Drop from afar, held %d" % case[0])
