# The same way up, played again, is drawn the same: nothing of what was drawn
# before stays in a fighter on the floor. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")
const Throws := preload("res://sim/throws.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")

## How far a bone or the weapon may differ between two drawings, in metres.
const SAME: float = 0.005
## How many ticks into the fall the lying is cut to, after a knockdown: what was
## drawn until then differs with each, and one alone may match by luck.
const CUTS: Array[int] = [0, 1, 2, 8, 14]
## Cloth is left out: it swings on from where it was, as cloth does.
const SWINGS: String = "Sash"


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.skip("art", "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for way: Array in [["shihou", "itsuki", "Skyhook"], ["itsuki", "shihou", "Rising Moon"]]:
		var s: RefCounted = Lie.new()
		await s._open([way[0], way[1]], 1.3)
		var game: Node = s._game
		Attacks.begin(game.session.state.fighters[0], game.session.state.fighters[1], way[2], true)
		for i: int in 320:
			var me: Dictionary = game.session.state.fighters[1]
			if me.action == Reactions.LIE and int(me.action_tick) >= 2:
				break
			await s._tick()
		var lying: Dictionary = game.session.state.duplicate(true)
		for how: String in ["rise", "roll", "spring"]:
			# The first replay follows other history than the two compared.
			await _replay(s, lying, how)
			var first: Dictionary = await _replay(s, lying, how)
			await _replay(s, lying, "rise" if how != "rise" else "roll")
			var again: Dictionary = await _replay(s, lying, how)
			var differs: Array[String] = _differ(first, again, 0)
			var label: String = way[1] + ", " + how
			t.ok(first.size() >= 8, "%s: seen for %d ticks" % [label, first.size()])
			t.ok(differs.is_empty(), "%s: drawn the same again, but %s" % [label, differs])
		await s._close()
		await _forward(t, way, lying)
	MatchView.models = models


# The replays above go back in time, which alone clears much of what is carried.
# Here time only runs on: knockdowns cut short into the same lying.
func _forward(t: Check, way: Array, lying: Dictionary) -> void:
	var seen: Array[Dictionary] = []
	var labels: Array[String] = []
	for knockdown: Array in _knockdowns(way):
		var blow: String = knockdown[0]
		var s: RefCounted = Lie.new()
		await s._open([way[0], way[1]], 0.9)
		var game: Node = s._game
		var fighters: Array = game.session.state.fighters
		if blow == "throw":
			fighters[0].buffers[Throws.BUTTON] = 1
			Throws.try_start(fighters[0], fighters[1])
		else:
			Attacks.begin(fighters[0], fighters[1], blow, true)
		for i: int in 120:
			await s._tick()
			if game.session.state.fighters[1].action in [Reactions.FALL, Reactions.LAUNCHED]:
				break
		for i: int in int(knockdown[1]):
			await s._tick()
		var next: Dictionary = game.session.state.duplicate(true)
		t.ok(next.fighters[1].action in [Reactions.FALL, Reactions.LAUNCHED],
				"%s: %s takes him off his feet" % [way[1], blow])
		next.fighters = lying.fighters.duplicate(true)
		seen.append(await _replay(s, next, "roll"))
		labels.append("%s cut %d" % [blow, knockdown[1]])
		await s._close()
	t.ok(seen[0].size() >= 8, "%s: seen for %d ticks" % [way[1], seen[0].size()])
	for i: int in range(1, seen.size()):
		var differs: Array[String] = _differ(seen[0], seen[i], 7)
		t.ok(differs.is_empty(), "%s: after %s the roll is drawn as after %s, but %s"
				% [way[1], labels[i], labels[0], differs])


static func _knockdowns(way: Array) -> Array:
	var all: Array = []
	for blow: String in [way[2], "throw"]:
		for cut: int in CUTS:
			all.append([blow, cut])
	return all


# Where two ways up are drawn apart from this tick on.
static func _differ(first: Dictionary, again: Dictionary, from: int) -> Array[String]:
	var differs: Array[String] = []
	for tick: int in first:
		for part: String in first[tick]:
			var far: float = (first[tick][part] as Vector3).distance_to(
					again.get(tick, {}).get(part, Vector3.INF))
			if tick >= from and far > SAME and differs.size() < 6:
				differs.append("%s %.0f cm at %d" % [part, far * 100.0, tick])
	return differs


# The way up from this lying, and where every bone and the weapon's two places
# along it were on each of its ticks.
static func _replay(s: RefCounted, lying: Dictionary, how: String) -> Dictionary:
	var game: Node = s._game
	game.session.state = lying.duplicate(true)
	var word: int = {"rise": 0, "roll": InputWord.UP, "spring": InputWord.JUMP}[how]
	var seen: Dictionary = {}
	for i: int in 70:
		var me: Dictionary = game.session.state.fighters[1]
		s._words[1] = word if me.action == Reactions.LIE and int(me.action_tick) >= 20 else 0
		await s._tick()
		me = game.session.state.fighters[1]
		if me.action != how:
			continue
		var model: Node3D = game.view.model(1)
		var skeleton: Skeleton3D = model.get("skeleton")
		var parts: Dictionary = {}
		for bone: int in skeleton.get_bone_count():
			if not skeleton.get_bone_name(bone).contains(SWINGS):
				parts[skeleton.get_bone_name(bone)] = skeleton.get_bone_global_pose(bone).origin
		var weapon: Transform3D = HeldWeapon.of(model.get("retarget"))
		parts["weapon"] = weapon.origin
		for axis: int in 3:
			parts["weapon axis %d" % axis] = weapon.origin + weapon.basis[axis] * 0.5
		seen[int(me.action_tick)] = parts
	return seen
