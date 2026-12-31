# The blow that takes the match leaves the beaten one dazed in one tick,
# whatever he was doing: the drawing gets there over a few, so no hand is put
# somewhere else at once. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Game := preload("res://tests/final_game.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Rounds := preload("res://sim/rounds.gd")

## The furthest a hand goes in a tick, in meters. Unjoined it goes over 1.
const MOST: float = 0.3


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for names: Array in [["shihou", "itsuki"], ["itsuki", "shihou"]]:
		for from: String in ["guard", "cut", "stagger"]:
			await _last_hit(t, names, from)
	MatchView.models = models


# The second fighter is beaten: standing, in the middle of his own cut, or
# already staggered.
func _last_hit(t: Check, names: Array, from: String) -> void:
	var g := Game.new()
	g.front.fighters.chosen.assign(names)
	g.begin()
	g.frames(30)
	var at: Dictionary = g.state()
	at.phase = Rounds.FIGHT
	at.wins = [2, 2]
	at.fighters[0].x = -7000
	at.fighters[1].x = 7000
	var loser: Dictionary = at.fighters[1]
	loser.health = 1
	if from == "stagger":
		loser.action = Reactions.STAGGER
		loser.action_tick = 0
		loser.stun = 60
	Attacks.begin(at.fighters[0], loser, _cut(g, 0), true)
	var last: Array[Vector3] = []
	var furthest: float = 0.0
	var dazed: int = 0
	for i: int in 90:
		# His own cut begins a little after the blow that takes him.
		if from == "cut" and i == 6:
			Attacks.begin(g.state().fighters[1], g.state().fighters[0], _cut(g, 1), true)
		g.frames()
		var model: Node3D = g.game.view.model(1)
		var rig: RefCounted = model.retarget.rig
		var now: Array[Vector3] = [model.transform * rig.at("LeftHand"),
				model.transform * rig.at("RightHand")]
		if g.state().fighters[1].action == Reactions.DAZED:
			dazed += 1
			for hand: int in last.size():
				furthest = maxf(furthest, now[hand].distance_to(last[hand]))
		last = now
	t.ok(dazed > 40, "%s from %s: the last hit leaves him dazed" % [names[1], from])
	t.ok(furthest < MOST, "%s from %s: a hand goes %.2f m at most in a tick"
			% [names[1], from, furthest])
	g.end()
	await (Engine.get_main_loop() as SceneTree).process_frame


static func _cut(g: Game, i: int) -> String:
	var rules: Dictionary = g.game.session.rules.fighters[g.state().fighters[i].who]
	return "Straight Cut" if rules.moves.has("Straight Cut") else str(rules.by_input["V"])
