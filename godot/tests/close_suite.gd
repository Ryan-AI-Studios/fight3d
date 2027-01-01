# Standing close, H, V and K with no direction are a close strike: when, against
# whom, and what it leaves.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Kit := preload("res://tests/sim_kit.gd")
const InputWord := preload("res://sim/input_word.gd")
const Reactions := preload("res://sim/reactions.gd")
const Actions := preload("res://sim/actions.gd")
const Rounds := preload("res://sim/rounds.gd")
const Perch := preload("res://sim/perch.gd")
const Repertoire := preload("res://modes/computer/repertoire.gd")
const Mind := preload("res://modes/computer/mind.gd")
const Levels := preload("res://modes/computer/levels.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const ClosePose := preload("res://view/close_pose.gd")
const MonkeyClose := preload("res://view/monkey/monkey_close.gd")
const MonkeyStrike := preload("res://view/monkey/monkey_strike.gd")

const BUTTONS: Array[int] = [InputWord.HORIZONTAL, InputWord.VERTICAL, InputWord.KICK]
const LETTERS: Array[String] = ["H", "V", "K"]
## Name, start, live, rest, height, reach in cm, damage, block and hit advantage.
const TABLE: Dictionary = {
	"itsuki": [["Lee Side", 12, 3, 16, "high", 95, 35, -3, 6],
			["Short Answer", 13, 3, 18, "mid", 95, 40, -6, 4],
			["Threshold", 14, 3, 18, "mid", 90, 40, -7, 5]],
	"shihou": [["Elbow Room", 12, 3, 17, "high", 90, 25, -4, 5],
			["Stub", 15, 3, 19, "mid", 100, 35, -7, 4],
			["Knock Knock", 14, 3, 18, "mid", 85, 30, -7, 4]],
}

var s: Kit


func run(t: Check) -> void:
	for who: String in ["itsuki", "shihou"]:
		var names: Array[String] = [who, who]
		s = Kit.new(names)
		_numbers(t, who)
		_distance(t, who)
		_opponent(t, who)
		_decided_at_the_start(t, who)
		_leaves(t, who)
		_stays_short(t, who)
		_replays(t, who)
		_computer(t, who)
		_long_knee(t, who)


# Both a distance apart and free, in a round being fought.
func _apart(distance: int) -> void:
	s.reset()
	s.state.phase = Rounds.FIGHT
	s.place(0, 0, 0)
	s.place(1, distance, 0)


func _close(letter: String) -> String:
	return s.rules.fighters[0].close[letter]


func _plain(letter: String) -> String:
	return s.rules.fighters[0].by_input[letter]


func _numbers(t: Check, who: String) -> void:
	for row: Array in TABLE[who]:
		var move: Dictionary = s.rules.fighters[0].moves[row[0]]
		var extra: int = int(move.live) - 1 + int(move.rest)
		t.equal([move.start, move.live, move.rest, move.height, int(move.reach) / 100, move.damage,
				int(move.block_stun) - extra, int(move.hit_stun) - extra, int(move.travel)],
				row.slice(1) + [1000], "%s matches the table" % row[0])


func _distance(t: Check, who: String) -> void:
	for i: int in 3:
		for case: Array in [[7000, true], [10999, true], [11000, false], [11100, false]]:
			_apart(case[0])
			s.hold(BUTTONS[i])
			var want: String = _close(LETTERS[i]) if case[1] else _plain(LETTERS[i])
			t.equal(s.fighter(0).attack, want, "%s: %s from %d" % [who, LETTERS[i], case[0]])
		# A press that aims somewhere is the ordinary one, move of its own or not.
		for way: Array in [[InputWord.LEFT, "away"], [InputWord.RIGHT, "toward"],
				[InputWord.UP, "up"], [InputWord.DOWN, "down"]]:
			_apart(9000)
			s.hold(int(way[0]) | BUTTONS[i])
			# The direction's own move, or the plain one where it has none.
			var by_input: Dictionary = s.rules.fighters[0].by_input
			var ordinary: String = by_input.get("%s %s" % [way[1], LETTERS[i]], _plain(LETTERS[i]))
			var said: String = "%s: %s with %s held" % [who, LETTERS[i], way[1]]
			# Shihou's away Kick is no attack: it takes him up his staff.
			if s.rules.fighters[0].get("perch", {}).get("input", "") == "%s %s" % [way[1], LETTERS[i]]:
				t.equal([s.fighter(0).attack, s.fighter(0).action], ["", Perch.ACTION], said + " goes up the staff")
			else:
				t.equal(s.fighter(0).attack, ordinary, said + " is the ordinary move")
	# Both at once, so neither turn comes first.
	_apart(9000)
	s.hold(BUTTONS[0], BUTTONS[0])
	t.equal([s.fighter(0).attack, s.fighter(1).attack], [_close("H"), _close("H")],
			who + ": both strike close on one tick")


func _opponent(t: Check, who: String) -> void:
	for case: Array in [["guard", 0, true], ["duck", 0, true], [Reactions.STAGGER, 0, true],
			[Reactions.BLOCKSTUN, 0, true], [Actions.TAKEOFF, 0, true], [Actions.LAND, 0, true],
			[Actions.AIR, 3000, false], [Reactions.LAUNCHED, 0, false],
			[Reactions.LAUNCHED, 3000, false], [Reactions.FALL, 0, false], [Reactions.LIE, 0, false],
			[Reactions.ROLL, 0, false], [Reactions.RISE, 0, false], [Reactions.SPRING, 0, false]]:
		_apart(9000)
		var other: Dictionary = s.fighter(1)
		other.action = case[0]
		other.y = case[1]
		other.stun = 30
		s.hold(BUTTONS[0])
		t.equal(s.fighter(0).attack, _close("H") if case[2] else _plain("H"),
				"%s: H against one in %s at height %d" % [who, case[0], case[1]])


func _decided_at_the_start(t: Check, who: String) -> void:
	for case: Array in [[30000, 9000, "H"], [9000, 30000, "H"]]:
		_apart(case[0])
		var me: Dictionary = s.fighter(0)
		me.action = Reactions.STAGGER
		me.stun = 4
		s.hold(BUTTONS[0])
		s.place(1, case[1], 0)
		s.hold(0, 0, 8)
		var near: bool = case[1] < 11000
		t.equal(me.attack, _close("H") if near else _plain("H"),
				"%s: pressed %d off, begun %d off" % [who, case[0], case[1]])
		s.place(1, case[0], 0)
		var name: String = me.attack
		s.hold(0, 0, 3)
		t.equal(me.attack, name, who + ": and not decided again")


func _leaves(t: Check, who: String) -> void:
	for letter: String in LETTERS:
		for guards: bool in [false, true]:
			_apart(7000)
			var button: int = BUTTONS[LETTERS.find(letter)]
			var guard: int = InputWord.GUARD if guards else 0
			s.hold(0, guard, 3)
			s.hold(button, guard)
			s.hold(0, guard, 60)
			var said: String = "block" if guards else "hit"
			t.equal(s.events.filter(func(e: Dictionary) -> bool: return e.kind == said).size(), 1,
					"%s: %s from touching bodies is a %s" % [who, _close(letter), said])
			var apart: int = int(s.fighter(1).x) - int(s.fighter(0).x)
			t.ok(apart > 11000, "%s: %s leaves them %d apart" % [who, _close(letter), apart])


func _stays_short(t: Check, who: String) -> void:
	for i: int in 2:
		_apart(9000)
		s.hold(BUTTONS[i], 0, 30)
		t.equal([s.fighter(0).long, s.events.filter(func(e: Dictionary) -> bool:
				return e.kind == "swing").size()], [0, 1],
				"%s: %s held never grows" % [who, _close(LETTERS[i])])
	for letter: String in LETTERS:
		var move: Dictionary = s.rules.fighters[0].moves[_close(letter)]
		t.ok(not move.has("long") and move.follow.is_empty(), who + ": no longer form or string")


func _replays(t: Check, who: String) -> void:
	_apart(11000 - 1)
	var before: Dictionary = s.state.duplicate(true)
	s.hold(BUTTONS[0], BUTTONS[1], 40)
	var after: Dictionary = s.state.duplicate(true)
	s.state = before
	s.hold(BUTTONS[0], BUTTONS[1], 40)
	t.ok(s.state == after, who + ": rewound across the choice, the same match")


func _computer(t: Check, who: String) -> void:
	var book := Repertoire.new(s.rules, 0)
	var near: Array = book.from(true).map(func(move: Dictionary) -> String: return move.name)
	var far: Array = book.from(false).map(func(move: Dictionary) -> String: return move.name)
	for letter: String in LETTERS:
		t.equal([near.has(_close(letter)), near.has(_plain(letter)), far.has(_close(letter)),
				far.has(_plain(letter))], [true, false, false, true],
				"%s: the computer knows what %s gives where" % [who, letter])
	for action: String in [Actions.IDLE, Reactions.LIE, Reactions.LAUNCHED]:
		_apart(9000)
		s.state.fighters[1].action = action
		var mind := Mind.new(s.rules, Levels.of("hard"), 1, 0)
		mind.look(s.state)
		t.equal(mind.near, action == Actions.IDLE,
				"%s: close strikes are not planned against one who is %s" % [who, action])


# The balance table may give the knee more live ticks: it stays up through them.
func _long_knee(t: Check, who: String) -> void:
	var knee: Dictionary = s.rules.fighters[0].moves[_close("K")].duplicate()
	knee.live = 9
	# Two ticks after the last live one, so half way down.
	var time: float = float(knee.start) + 9.0
	var pose: Dictionary = ClosePose.at(knee, time, 1.75, AttackPose.guard(1.75), Vector3(0.7, 1.0, 0.0)) \
			if who == "itsuki" else MonkeyClose.at(knee, time, MonkeyStrike._ready_pose(), Vector3(0.6, 1.0, 0.0))
	t.ok(pose.kneeup > 0.0 and pose.kneeup < 1.0, who + ": a long-lived knee comes down after its live ticks")
