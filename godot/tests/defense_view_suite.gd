# What a player reads of rounds, throws and Deflect: the banner, the one line
# of who did what, gold for a Deflect that worked and nothing else, the poses.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const Kit := preload("res://tests/sim_kit.gd")
const Hud := preload("res://ui/fight_hud.gd")
const Calls := preload("res://ui/match_calls.gd")
const Look := preload("res://view/effects/look.gd")
const Contacts := preload("res://view/match_contacts.gd")
const BodyPose := preload("res://view/body_pose.gd")
const Loader := preload("res://data/loader.gd")
const InputWord := preload("res://sim/input_word.gd")
const Hub := preload("res://input/hub.gd")
const Events := preload("res://tests/input_events.gd")

var s := Strike.new()
var k: Kit = s.k


func run(t: Check) -> void:
	_banner(t)
	_lines(t)
	_effects(t)
	_poses(t)
	_keys(t)


func _banner(t: Check) -> void:
	var state: Dictionary = {"phase": "opening", "round": 2, "winner": -1, "wins": [1, 0]}
	t.equal(Hud.banner(state), "Round 2", "the round is named as it opens")
	state.phase = "fight"
	t.equal(Hud.banner(state), "", "nothing covers the fight")
	state.phase = "closing"
	state.winner = 1
	t.equal(Hud.banner(state), "Player 2 takes the round", "who took it")
	state.winner = 2
	t.ok("Draw" in Hud.banner(state), "or both")
	var level: Dictionary = {"phase": "over", "wins": [3, 3]}
	t.equal(Hud.banner(level), "Draw\nJump to play again", "a level end names no winner")
	state.phase = "over"
	state.wins = [3, 1]
	t.ok("Player 1 wins" in Hud.banner(state) and "Jump" in Hud.banner(state),
			"the match, and how to go again")


func _say(kind: String, who: int, move: String = "", phase: String = "fight") -> Calls:
	var calls := Calls.new()
	calls.observe([{"kind": kind, "who": who, "move": move, "strength": 0}], {"phase": phase})
	return calls


func _lines(t: Check) -> void:
	for case: Array in [["grab", 0, "", "Player 1 has a hold"], ["escape", 1, "", "Player 2 escaped"],
			["hit", 1, "Throw", "Player 2 threw player 1"], ["deflected", 1, "", "Player 2 deflected"],
			["deflect_failed", 0, "", "Player 1 missed a Deflect"]]:
		var calls: Calls = _say(case[0], case[1], case[2])
		t.ok(case[3] in calls.text, "%s is said: %s" % [case[0], calls.text])
		t.equal(calls.color == Look.DEFLECT_GOLD, case[0] == "deflected", "gold only if it worked")
	t.equal(_say("hit", 0, "Heel").text, "", "an ordinary hit says nothing")
	var line: Calls = _say("escape", 0)
	for i: int in Calls.LINGER:
		line.observe([], {"phase": "fight"})
	t.equal(line.text, "", "a line goes away")


# The events of real exchanges become effects, and only a Deflect is gold.
func _effects(t: Check) -> void:
	s.begin("Straight Cut", 15000)
	k.hold(0, 0, 12)
	k.hold(0, InputWord.GUARD | InputWord.LEFT)
	k.hold(0, 0, 8)
	var kinds: Array = Contacts.read(k.events, k.state, k.rules).map(
			func(e: Dictionary) -> String: return e.kind)
	t.equal(kinds.count("deflect"), 1, "one gold burst for a Deflect that worked")
	k.reset()
	s.apart(60000)
	k.hold(0, InputWord.GUARD | InputWord.LEFT)
	k.hold(0, 0, 40)
	t.equal(k.events.filter(func(e: Dictionary) -> bool:
		return e.kind == "deflect_failed" and e.who == 1).size(), 1, "it was tried and failed")
	t.equal(Contacts.read(k.events, k.state, k.rules), [], "none for one that did not")
	k.reset()
	s.apart(10000)
	k.hold(InputWord.THROW)
	k.hold(0, 0, 40)
	var thrown: Array = Contacts.read(k.events, k.state, k.rules).map(
			func(e: Dictionary) -> String: return e.kind)
	t.equal(thrown, ["hit", "hit", "knockdown"], "a small flash at the grip, then the throw")
	k.reset()
	s.apart(10000)
	k.hold(InputWord.THROW, InputWord.THROW)
	k.hold(0, 0, 20)
	t.equal(Contacts.read(k.events, k.state, k.rules).map(
			func(e: Dictionary) -> String: return e.kind), ["block"], "a broken one is a clash")


func _poses(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	var guard: Dictionary = BodyPose.of("guard", 1.0, rules, 1.75)
	var reach: Dictionary = BodyPose.of("throw", 15.0, rules, 1.75)
	t.ok((reach.off_hand as Vector3).x > (reach.hand as Vector3).x + 0.6 and reach.balance == 1.0,
			"a hand comes out ahead of the sword before a throw lands")
	var up: Dictionary = BodyPose.of("deflect", 5.0, rules, 1.75)
	var missed: Dictionary = BodyPose.of("deflect", 20.0, rules, 1.75)
	t.ok((up.hand as Vector3).distance_to(guard.hand) > 0.2, "a Deflect is no guard")
	t.ok((up.hand as Vector3).y - (missed.hand as Vector3).y > 0.4, "and a missed one droops")


# The keys the game itself uses take no player's place.
func _keys(t: Check) -> void:
	var hub := Hub.new(Events.clean_folder("fkeys"))
	for code: int in [KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
		t.equal(hub.router.try_join(Events.key(code, true), hub.profiles), -1, "F key joins nobody")
	t.equal(hub.router.try_join(Events.key(KEY_F, true), hub.profiles), 0, "any other key does")
