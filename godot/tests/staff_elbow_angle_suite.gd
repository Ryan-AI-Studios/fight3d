# The staff fighter's elbows by the angle they stand at about the line from
# shoulder to hand: past what an arm does, on every tick of every planned strike,
# landed and missed. The range in elbow_range_suite lets go with the hand above
# the shoulder, and an elbow turned the wrong way round passed it there. Needs
# the art.
extends RefCounted

const Bend := preload("res://view/model/sword_elbow.gd")
const ArmTurns := preload("res://view/model/arm_turns.gd")
const ArmDraws := preload("res://tests/arm_draws.gd")
const Strike := preload("res://tests/strike_kit.gd")
const MatchView := preload("res://view/match_view.gd")
const TickClock := preload("res://tests/tick_clock.gd")
const Art := preload("res://view/model/art.gd")

## The other this far off is never touched.
const AWAY: int = 80000
## An elbow this far past the angle an arm gets to, in degrees, is at fault.
const GOOD: float = 15.0
## Where an elbow is at fault today: [first tick, last, the worst of them]. Named
## so that none grows and no new one comes in; most are elbows turned right round.
const NAMED: Dictionary = {
	"Lazy Swing|misses|Left": [[3, 4, 71], [10, 14, 47]],
	"Lazy Swing|misses|Right": [[2, 2, 29], [22, 29, 29]],
	"Other Way|misses|Right": [[32, 35, 21]],
	"Pole Drop|misses|Left": [[4, 15, 210]],
	"Pole Drop|misses|Right": [[3, 14, 68]],
	"Double Drop|lands|Left": [[3, 14, 176]],
	"Double Drop|lands|Right": [[2, 11, 201], [20, 20, 16], [30, 34, 27]],
	"Double Drop|misses|Left": [[3, 12, 176]],
	"Double Drop|misses|Right": [[2, 11, 201], [20, 35, 41]],
	"Millwheel|lands|Left": [[23, 23, 29]],
	"Millwheel|misses|Right": [[27, 27, 20]],
	"Stone Poke|lands|Left": [[22, 35, 157]],
	"Stone Poke|lands|Right": [[2, 5, 30], [13, 14, 29]],
	"Stone Poke|misses|Right": [[2, 5, 30], [13, 13, 20]],
	"Tail Feint|lands|Left": [[5, 6, 60], [9, 17, 47]],
	"Tail Feint|lands|Right": [[2, 2, 16]],
	"Tail Feint|misses|Left": [[5, 6, 60], [9, 17, 47]],
	"Tail Feint|misses|Right": [[2, 2, 16]],
	"Skyhook|lands|Left": [[22, 24, 78]],
	"Skyhook|misses|Left": [[28, 42, 48]],
	"Grass Sweep|lands|Left": [[5, 6, 31]],
	"Grass Sweep|lands|Right": [[2, 8, 27], [10, 11, 24]],
	"Grass Sweep|misses|Left": [[5, 6, 31]],
	"Grass Sweep|misses|Right": [[2, 8, 27], [10, 11, 24]],
	"Toe Crusher|lands|Left": [[5, 16, 139], [26, 34, 93]],
	"Toe Crusher|lands|Right": [[3, 3, 19]],
	"Toe Crusher|misses|Left": [[5, 18, 139], [23, 34, 82]],
	"Toe Crusher|misses|Right": [[3, 3, 19]],
	"Monkey Leap|lands|Left": [[3, 9, 155]],
	"Monkey Leap|lands|Right": [[2, 5, 64]],
	"Monkey Leap|misses|Left": [[3, 9, 155]],
	"Monkey Leap|misses|Right": [[2, 5, 64], [39, 39, 17]],
	"Mountain Fall|lands|Left": [[7, 15, 25], [24, 25, 46], [27, 28, 75], [32, 32, 25]],
	"Mountain Fall|lands|Right": [[6, 26, 186]],
	"Mountain Fall|misses|Left": [[7, 15, 25], [24, 26, 53]],
	"Mountain Fall|misses|Right": [[6, 24, 186]],
	"Tumbling Swing|lands|Left": [[2, 12, 146], [15, 15, 27]],
	"Tumbling Swing|lands|Right": [[15, 17, 74]],
	"Tumbling Swing|misses|Left": [[2, 12, 146]],
	"Tumbling Swing|misses|Right": [[16, 17, 37], [19, 20, 23]],
	"Air Swing|lands|Left": [[2, 2, 84], [5, 7, 35]],
	"Air Swing|misses|Left": [[2, 2, 84], [5, 6, 35]],
	"Air Smash|lands|Left": [[3, 3, 16], [5, 7, 22], [9, 11, 98]],
	"Air Smash|lands|Right": [[3, 9, 190], [11, 17, 27]],
	"Air Smash|misses|Left": [[3, 3, 16], [5, 7, 22], [9, 10, 76]],
	"Air Smash|misses|Right": [[3, 9, 190], [12, 14, 30], [16, 17, 17]],
	"Root and Branch|lands|Left": [[8, 13, 60], [20, 22, 139]],
	"Root and Branch|lands|Right": [[6, 24, 191]],
	"Root and Branch|misses|Left": [[8, 13, 60], [20, 21, 51]],
	"Root and Branch|misses|Right": [[6, 20, 191]],
	"Felled Tree|lands|Left": [[8, 9, 53], [16, 21, 164]],
	"Felled Tree|lands|Right": [[7, 19, 203], [40, 46, 34]],
	"Felled Tree|misses|Left": [[8, 9, 53], [16, 20, 95]],
	"Felled Tree|misses|Right": [[7, 18, 203], [27, 27, 48], [39, 48, 82]],
}


func run(t: RefCounted) -> void:
	if Art.manifest("shihou").is_empty():
		t.ok(true, "no art here, so no elbows to watch")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	var strike := Strike.new(["shihou", "itsuki"])
	var view := MatchView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.build(strike.k.rules)
	view._clock = TickClock.new()
	var found: Dictionary = measure(view, strike)
	for key: String in found:
		_held(t, key, found[key])
	for key: String in NAMED:
		t.ok(found.has(key), "%s is named and was not measured" % key)
	view.queue_free()
	MatchView.models = models


static func _held(t: RefCounted, key: String, ticks: Dictionary) -> void:
	var worst: Dictionary = {}
	var fault: String = ""
	for tick: int in ticks:
		var most: float = GOOD
		for span: Array in NAMED.get(key, []):
			if tick >= int(span[0]) and tick <= int(span[1]):
				most = span[2]
				worst[span[0]] = maxf(worst.get(span[0], 0.0), ticks[tick])
		if ticks[tick] > most:
			fault = "%.0f degrees past at tick %d, %.0f at most" % [ticks[tick], tick, most]
	t.ok(fault.is_empty(), "%s elbow: %s" % [key, fault])
	for span: Array in NAMED.get(key, []):
		t.ok(float(worst.get(span[0], 0.0)) > GOOD - 1.0,
				"%s elbow is good from tick %d now: take that span off" % [key, span[0]])


## {"Strike|lands|Left": {tick: degrees past}} for every draw that is a new tick.
static func measure(view: Node, strike: RefCounted) -> Dictionary:
	var found: Dictionary = {}
	for name: String in ArmTurns.TURNS:
		for far: int in [0, AWAY]:
			var model: Node3D = view.model(0)
			model.reset()
			var draws: Array = ArmDraws.of(strike, name, far)
			if draws.is_empty():
				continue
			view.draw_between(draws[0][0], draws[0][0], 1.0)
			for draw: Array in draws:
				view.draw_between(draw[0], draw[1], 1.0)
				model.settle(1.0 / 60.0)
				if not draw[3]:
					continue
				var rig: RefCounted = model.retarget.rig
				var chest: Basis = rig.turned("UpperChest")
				for side: String in ["Left", "Right"]:
					var sign_of: float = -1.0 if side == "Left" else 1.0
					var s: Vector3 = rig.at(side + "UpperArm")
					var h: Vector3 = rig.at(side + "Hand")
					var angle: float = Bend.angle(s, rig.at(side + "LowerArm"), h, chest, sign_of)
					var may: Vector3 = Bend.limits(s, h, chest, sign_of)
					var past: float = 0.0 if is_nan(angle) else maxf(0.0, maxf(angle - may.z, may.x - angle))
					var key: String = "%s|%s|%s" % [name, "lands" if far == 0 else "misses", side]
					if not found.has(key):
						found[key] = {}
					found[key][int(draw[2])] = past
	return found
