# Itsuki holds his sword with both hands wherever a cut can hit, at a hitting
# distance and when it misses: on the finished model, so only with the private art.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const Art := preload("res://view/model/art.gd")
const Lunge := preload("res://view/model/lunge.gd")

## The two stand this far apart, in units, for a cut that misses.
const MISSING: int = 30000

## Live ticks drawn in the case being looked at.
var _live: int = 0


func run(t: Check) -> void:
	var models: bool = MatchView.models
	MatchView.models = true
	if Art.manifest("itsuki").is_empty():
		print("sword_grip: SKIPPED, without the private art")
		t.ok(true, "nothing to check")
	else:
		_grip(t)
	MatchView.models = models
	await (Engine.get_main_loop() as SceneTree).process_frame


func _grip(t: Check) -> void:
	var strike := Strike.new()
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	var model: Node3D = view.model(0)
	model.set_process(false)
	var let_go := PackedStringArray()
	var unmet := PackedStringArray()
	for name: String in strike.moves:
		var move: Dictionary = strike.moves[name]
		if move.kind == "kick":
			continue
		# Hitting and missing, drawn once a tick as the game mostly does, and between ticks.
		for case: Array in [[MISSING, [1.0]], [MISSING, [0.5, 1.0]], [strike.edge(name, -3000), [1.0]],
				[strike.edge(name, -3000), [0.5, 1.0]]]:
			var distance: int = case[0]
			model.reset()
			_live = 0
			var off: bool = false
			# From a stance he has stood in, as in a fight, where the move starts from one.
			if int(move.string) <= 1 and move.direction not in ["air", "run"]:
				strike.k.reset()
				strike.apart(distance)
				for tick: int in 60:
					_draw(view, strike, 0, [1.0])
				off = _draw(view, strike, strike.press(name), case[1])
			else:
				strike.begin(name, distance)
				view.draw_between(strike.k.state, strike.k.state, 1.0)
			for tick: int in int(move.total):
				off = _draw(view, strike, 0, case[1]) or off
				if off:
					let_go.append("%s at %.1f m, tick %d" % [name, distance / 10000.0,
							int(strike.k.fighter(0).attack_tick)])
					break
			# A lunge one hand makes has no live tick for two.
			if _live == 0 and not Lunge.ONE_HANDED.has(name):
				unmet.append("%s at %.1f m" % [name, distance / 10000.0])
	t.ok(unmet.is_empty(), "every two-handed cut was seen while it can hit: %s" % ", ".join(unmet))
	t.ok(let_go.is_empty(), "no two-handed cut lets go while it can hit: %s" % ", ".join(let_go))
	view.free()


# A tick with this input, drawn at these fractions of it. Whether a hand was off
# the hilt on a live tick.
func _draw(view: MatchView, strike: Strike, word: int, fractions: Array) -> bool:
	var older: Dictionary = strike.k.state.duplicate(true)
	strike.k.hold(word, 0)
	view.observe(strike.k.state)
	var fighter: Dictionary = strike.k.fighter(0)
	var off: bool = false
	for fraction: float in fractions:
		view.draw_between(older, strike.k.state, fraction)
		var retarget: RefCounted = view.model(0).retarget
		var move: Dictionary = strike.moves.get(fighter.attack, {})
		var on: int = int(fighter.attack_tick)
		if not move.is_empty() and move.kind != "kick" and not retarget.lunge.one_handed \
				and on >= int(move.start) and on < int(move.start) + int(move.live):
			_live += 1
			off = off or retarget.off_hand.free
	return off
