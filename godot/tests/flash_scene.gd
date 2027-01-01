# Every case opens its own scene, because seeds, shake, tick and cloth carry over.
# The scene a flash count runs in, stepped a tick at a time, and what the rules
# alone say of where a move lands. Not a suite.
extends SceneTree

const Match := preload("res://sim/match.gd")
const Attacks := preload("res://sim/attacks.gd")
const InputWord := preload("res://sim/input_word.gd")
const FinalScene := preload("res://view/final/final_scene.gd")

## Meters apart: where the search for a move's edge starts.
const FAR: float = 6.0

var _scene: Node
var _mode: String = ""
## Who stands in the open scene, and whether a case has been counted in it.
var _pair: Array[String] = []
var _used: bool = false
## Set when a picture was taken without the HUD: the tool then fails.
static var unseen: bool = false


# The word pressed on a tick, mirrored for the player on the right.
static func _word(presses: Array, tick: int, mirrored: bool) -> int:
	var passed: int = 0
	for press: Array in presses:
		passed += int(press[1])
		if tick < passed:
			var word: int = press[0]
			if mirrored and word & (InputWord.LEFT | InputWord.RIGHT) != 0:
				word ^= InputWord.LEFT | InputWord.RIGHT
			return word
	return 0


# What is counted is what a player sees in a match: the bars, names, clock and
# round text, and the key line with F4. Both players are joined for it, so that no
# notice asks them to, which nobody sees once a match is on.
static func join(hub: Object) -> void:
	hub.joining = true
	for key: int in [KEY_J, KEY_KP_1]:
		var press := InputEventKey.new()
		press.physical_keycode = key as Key
		press.pressed = true
		hub.handle(press)


# The picture to be counted.
static func picture(tree: SceneTree, hud: Node, state: Dictionary) -> Image:
	if not unseen and hud_missing(hud, state):
		unseen = true
		print("MISSED the HUD is not seen in a picture counted")
	return tree.root.get_texture().get_image()


# A HUD that is not seen makes the count another game's, unless the game itself
# takes it away, as the Final Stroke's scene does.
static func hud_missing(hud: Node, state: Dictionary) -> bool:
	return not FinalScene.playing(state) and not hud_seen(hud)


# Whether the health bars and the clock are seen.
static func hud_seen(hud: Node) -> bool:
	if not (hud is CanvasLayer and hud.is_inside_tree() and (hud as CanvasLayer).visible):
		return false
	var shown: Array = (hud.get("_fills") as Array) + [hud.get("_clock")]
	return shown.all(func(item: CanvasItem) -> bool: return item.is_visible_in_tree())


func _open(one: String, two: String) -> void:
	_pair.assign([one, two])
	_used = false
	_scene = (load("res://modes/versus.tscn") as PackedScene).instantiate()
	_scene.fighters.assign([one, two])
	root.add_child(_scene)
	join(_scene.hub_node.hub)
	_scene.session.rules.combat.endless = 1
	_scene.set_physics_process(false)
	while _scene.effects.warming:
		await process_frame
	_scene.set_process(false)
	_scene.effects.effects.set_reduced_flash(_mode == "reduced")
	for i: int in 2:
		var model: Node3D = _scene.view.model(i)
		if model != null:
			model.set_process(false)
			model.call("reset")


func _fresh() -> Dictionary:
	var state: Dictionary = Match.new_state(_scene.session.rules)
	state.phase = "fight"
	return state


# The state with the two this far apart.
func _placed(gap: float) -> Dictionary:
	var state: Dictionary = _fresh()
	var half: int = roundi(gap * 5000.0)
	state.fighters[0].x = -half
	state.fighters[1].x = half
	return state


func _lands(events: Array, by: int) -> bool:
	return events.any(func(event: Dictionary) -> bool:
			return event.kind in ["hit", "counter", "launch"] and int(event.who) == by)


# The farthest the move still lands from with these presses, by the rules alone, or -1.
func _edge(name: String, by: int, own: Array) -> float:
	var rules: Dictionary = _scene.session.rules
	var gap: float = FAR
	while gap >= 0.8:
		var state: Dictionary = _placed(gap)
		Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
		for i: int in 90:
			var words: Array = [0, 0]
			words[by] = _word(own, i, by == 1)
			if _lands(Match.advance(state, rules, words), by):
				return gap
		gap -= 0.1
	return -1.0


# The other's move to be caught in and the tick to begin it, by the rules alone,
# so that the forced move lands as a Counter Hit: the slow cut where that does,
# else another slow move, as some attacks pass by the cut's wind-up. Empty if
# none does.
func _catch(name: String, by: int, gap: float, own: Array, slow: String) -> Array:
	var rules: Dictionary = _scene.session.rules
	var theirs: Dictionary = rules.fighters[_fresh().fighters[1 - by].who].moves
	for other: String in _candidates(theirs, slow):
		for begins: int in range(0, 50, 2):
			var state: Dictionary = _placed(gap)
			Attacks.begin(state.fighters[by], state.fighters[1 - by], name, true)
			for i: int in 90:
				if i == begins:
					Attacks.begin(state.fighters[1 - by], state.fighters[by], other, true)
				var words: Array = [0, 0]
				words[by] = _word(own, i, by == 1)
				var events: Array = Match.advance(state, rules, words)
				if events.any(func(event: Dictionary) -> bool: return event.kind in ["hit", "counter", "launch"]):
					if i > begins and events.any(func(event: Dictionary) -> bool:
							return event.kind == "counter" and int(event.who) == by):
						return [other, begins]
					break
	return []


# The moves a fighter may be caught in, the slow cut first where it is one of his.
static func _candidates(theirs: Dictionary, slow: String) -> Array:
	var names: Array = [slow] if theirs.has(slow) else []
	names.append_array(theirs.keys().filter(func(other: String) -> bool:
			return not theirs[other].kind in ["beam", "projectile"] and int(theirs[other].start) >= 18))
	return names


# The ticks of the changes, counted from the contact.
static func _after(changes: PackedInt32Array, contact: int) -> PackedInt32Array:
	var after := PackedInt32Array()
	for tick: int in changes:
		after.append(tick - contact)
	return after


func _tick(words: Array = [0, 0]) -> void:
	_scene.step(words)
	_scene.view.draw_between(_scene._older, _scene.session.state, 1.0)
	_scene.effects.frame(1.0 / 60.0, false, _scene.session.state, _scene.session.rules)
	_scene.frame_stage(false)
	await process_frame
	# Cloth and tail move by a tick, not by how long the picture took.
	for i: int in 2:
		var model: Node3D = _scene.view.model(i)
		if model != null:
			model.call("settle", 1.0 / 60.0)
