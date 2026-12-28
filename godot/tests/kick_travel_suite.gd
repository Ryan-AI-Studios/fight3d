# How far a kick's drawn hips move in one tick, in matches played by the rules:
# the step toward the opponent going out and the way back, on a hit, after which
# the opponent is knocked away, and on a miss. The rules' own travel is taken off:
# over the ground, and for a kick in the air the arc of the jump too.
extends RefCounted

const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const Loader := preload("res://data/loader.gd")
const MatchView := preload("res://view/match_view.gd")

## About 12 cm: the push kick's first tick back, as its opponent is knocked
## away, is a little over.
const LIMIT: float = 0.135
## Where the opponent may stand, in sim units: near to far, and aside.
const DISTANCES: Array[int] = [7000, 8500, 10000, 11500, 13000, 14500, 16000, 17500, 19000, 20500,
		22000, 23500]
const ASIDE: Array[int] = [0, 7000]
## What the opponent holds: nothing, walking away, or a jump.
const HELD: Array[int] = [0, InputWord.RIGHT, InputWord.JUMP]


func run(t: RefCounted) -> void:
	var rules: Dictionary = Loader.load_rules().rules
	for name: String in rules.fighters[0].moves:
		var move: Dictionary = rules.fighters[0].moves[name]
		if move.kind != "kick":
			continue
		var most: Dictionary = {}
		for key: String in ["hit out", "hit back", "miss out", "miss back"]:
			most[key] = [0.0, ""]
		for distance: int in DISTANCES:
			for aside: int in ASIDE:
				for held: int in HELD:
					_play(rules, name, distance, aside, held, most)
		var line: String = "Hips %s:" % name
		for key: String in most:
			line += " %s %.2f," % [key, most[key][0]]
		print(line.trim_suffix(","))
		for key: String in most:
			t.ok(most[key][0] <= LIMIT, "%s, %s: the hips move %.2f m in a tick (%s)"
					% [name, key, most[key][0], most[key][1]])


# Plays one kick and keeps the largest step of each part of it.
func _play(rules: Dictionary, name: String, distance: int, aside: int, held: int,
		most: Dictionary) -> void:
	var view: Node3D = MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(rules)
	var state: Dictionary = Match.new_state(rules)
	var fighter: Dictionary = state.fighters[0]
	var other: Dictionary = state.fighters[1]
	fighter.x = -distance / 2
	other.x = distance - distance / 2
	other.z = aside
	var move: Dictionary = rules.fighters[fighter.who].moves[name]
	var inputs: Array = [0, held]
	if move.direction == "air":
		Match.advance(state, rules, [InputWord.JUMP, 0])
		for i: int in 9:
			Match.advance(state, rules, [0, 0])
	Attacks.begin(fighter, other, name, move.direction != "air")
	var body: Node3D = view.body(0)
	var hips: Node3D = body.call("kicking_foot").get_parent().get_parent().get_parent()
	view.draw_between(state, state, 1.0)
	var travel := Vector3(1.0, 1.0 if move.direction == "air" else 0.0, 1.0)
	var before: Vector3 = hips.global_position - body.position * travel
	var steps: Array = []
	var hit: bool = false
	# Two ticks more, so that the step back into the guard is measured too.
	var after: int = 0
	while after < 2:
		if fighter.attack != name:
			after += 1
		var older: Dictionary = state.duplicate(true)
		var events: Array = Match.advance(state, rules, inputs)
		fighter = state.fighters[0]
		for event: Dictionary in events:
			hit = hit or (event.kind == "hit" and event.who == 0)
		# The end of the tick: body and pose are both where the state has them.
		view.draw_between(older, state, 1.0)
		var now: Vector3 = hips.global_position - body.position * travel
		# Past the move's end the tick counter has started again: that is the way back.
		var tick: int = int(older.fighters[0].attack_tick) if after == 0 else int(move.total) + after - 1
		steps.append([before.distance_to(now), tick < int(move.start), tick])
		before = now
	for step: Array in steps:
		var key: String = ("hit " if hit else "miss ") + ("out" if step[1] else "back")
		if step[0] > most[key][0]:
			most[key] = [step[0], "at %d, %d, holding %d, tick %d" % [distance, aside, held, step[2]]]
	view.free()
