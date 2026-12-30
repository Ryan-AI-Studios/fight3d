# What a blow weighs: the low thud under it, how far the other sounds step back
# and what the pads are told. Read from the confirmed events and the states; the
# rules never hear of it. A scene's own sounds are the owner's picks and stay as
# they are; its biggest moment is only felt.
extends RefCounted

const UltimateScene := preload("res://view/energy/ultimate_scene.gd")
const MountainScene := preload("res://view/energy/mountain_scene.gd")
const FinalScene := preload("res://view/final/final_scene.gd")
const MoonScene := preload("res://view/final/moon_scene.gd")
const Units := preload("res://view/units.gd")

const THROW: String = "Throw"
## The thud of each tier. A tier without one is a light blow or a block.
const THUD: Dictionary = {"heavy": "thud_heavy", "counter": "thud_launch",
		"launch": "thud_launch", "last": "thud_launch", "slam": "thud_slam"}
## Weightiest first: one frame has one thud.
const THUDS: Array[String] = ["thud_slam", "thud_launch", "thud_heavy"]
## How many decibels the other sounds step back under each.
const DUCK: Dictionary = {"thud_heavy": 3.0, "thud_launch": 6.0, "thud_slam": 6.0}
## The quiet before a scene's biggest moment, in its ticks.
const HUSH_TICKS: int = 15
## That moment, in the scene's ticks, by the striker's name.
const ULTIMATE_AT: Dictionary = {"Itsuki": UltimateScene.CLICK + 3, "Shihou": MountainScene.LAND}
const FINAL_AT: Dictionary = {"Itsuki": FinalScene.TEAR, "Shihou": MoonScene.LAUNCH}

## This tick's blows, as {"id", "tier", "by", "on", "at"}: who struck, who was
## struck and where. An id stands for one blow however often its tick is played.
var blows: Array = []
## Whether a scene is about to strike.
var hush: bool = false
## Each fighter's health as last seen: only the blow that takes the rest is last.
var _health: Array = [1, 1]
## Per fighter: the throw that has him in the air, or {}.
var _thrown: Array = [{}, {}]
## The scene tick last seen, or -1.
var _scene: int = -1


## Once for each tick, before the landings are told.
func read(events: Array, state: Dictionary, rules: Dictionary) -> void:
	blows = []
	var countered: Array = []
	var launched: Array = []
	for event: Dictionary in events:
		if event.kind == "counter":
			countered.append(int(event.who))
		elif event.kind == "launch":
			launched.append(int(event.who))
	for event: Dictionary in events:
		if not event.kind in ["hit", "block"]:
			continue
		var by: int = event.who
		var blow: Dictionary = {"id": event.id, "tier": "block", "by": by, "on": 1 - by,
				"tick": int(event.tick), "at": Units.point(event.x, event.y, event.z)}
		if event.kind == "block":
			blows.append(blow)
			continue
		if event.move == THROW:
			# It weighs in as he lands.
			_thrown[1 - by] = blow
			continue
		var move: Dictionary = rules.fighters[state.fighters[by].who].moves.get(event.move, {})
		if move.is_empty():
			continue
		# A scene's own blow is heard and felt in the scene.
		if int(move.get("scene", 0)) > 0:
			continue
		var heavy: bool = int(move.damage) >= int(rules.combat.heavy_damage)
		blow.tier = "heavy" if heavy else "light"
		if launched.has(by):
			blow.tier = "launch"
		elif heavy and countered.has(by):
			blow.tier = "counter"
		if int(state.fighters[1 - by].health) == 0 and int(_health[1 - by]) > 0 \
				and int(rules.combat.endless) == 0:
			blow.tier = "last"
		blows.append(blow)
	for i: int in 2:
		_health[i] = int(state.fighters[i].health)
	_read_scene(state, rules)


## The thrown fighter reaches the floor.
func slam(fallen: int, at: Vector3) -> void:
	if (_thrown[fallen] as Dictionary).is_empty():
		return
	var blow: Dictionary = _thrown[fallen]
	blow.tier = "slam"
	blow.at = at
	# Weighed now, not when he was taken hold of.
	blow.erase("tick")
	blows.append(blow)
	_thrown[fallen] = {}


func clear() -> void:
	blows = []
	hush = false
	_health = [1, 1]
	_thrown = [{}, {}]
	_scene = -1


func _read_scene(state: Dictionary, rules: Dictionary) -> void:
	hush = false
	var who: int = UltimateScene.striker(state)
	var moments: Dictionary = ULTIMATE_AT
	var total: int = 0
	if who >= 0:
		total = UltimateScene.move_of(state, rules).scene
	elif FinalScene.playing(state):
		who = FinalScene.striker(state)
		moments = FINAL_AT
		total = rules.fighters[state.fighters[who].who].final_ticks
	if who < 0:
		_scene = -1
		return
	var name: String = rules.fighters[state.fighters[who].who].name
	var now: int = total - int(state.scene_left)
	if moments.has(name):
		var moment: int = moments[name]
		hush = now >= moment - HUSH_TICKS and now < moment
		if now >= moment and _scene < moment:
			var final: bool = moments == FINAL_AT
			blows.append({"id": "%s %d" % ["final" if final else "ultimate", int(state.tick) - now],
					"tier": "final" if final else "slam", "by": who, "on": 1 - who, "at": Vector3.ZERO})
	_scene = now
