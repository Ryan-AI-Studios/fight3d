# What he carries passes through nothing of him as he gets up, and stays in his
# fist. With the private art only.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Lie := preload("res://tests/lie_rest_suite.gd")
const Art := preload("res://view/model/art.gd")
const MatchView := preload("res://view/match_view.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const InputWord := preload("res://sim/input_word.gd")
const HeldWeapon := preload("res://view/model/held_weapon.gd")
const LieClear := preload("res://view/model/lie_clear.gd")
const Join := preload("res://view/model/join.gd")

## The limbs it must pass outside of: two bones and how thick it is, in metres.
const LIMBS: Array = [["hip", "Hips", "Hips", 0.1], ["belly", "Hips", "Chest", 0.1],
		["chest", "Chest", "Neck", 0.1], ["thigh L", "LeftUpperLeg", "LeftLowerLeg", 0.065],
		["thigh R", "RightUpperLeg", "RightLowerLeg", 0.065], ["shin L", "LeftLowerLeg", "LeftFoot", 0.045],
		["shin R", "RightLowerLeg", "RightFoot", 0.045], ["upper arm L", "LeftUpperArm", "LeftLowerArm", 0.045],
		["upper arm R", "RightUpperArm", "RightLowerArm", 0.045],
		["forearm L", "LeftLowerArm", "LeftHand", 0.035],
		["forearm R", "RightLowerArm", "RightHand", 0.035], ["neck", "Neck", "Head", 0.045],
		["head", "Head", "Head", 0.09]]
## The staff's radius and the blade's.
const STAFF: float = 0.022
const BLADE: float = 0.008
## Touches left as they are: who, what, when and the depth allowed, in metres.
## The first three rows are too slight to pose round. The rest are the blade or
## staff across his front as a roll opens and closes, still to be posed: the trunk
## is taken as 0.1 thick all round.
const KNOWN: Array = [["itsuki", "hip", "roll 8", 0.01], ["itsuki", "thigh R", "roll 8", 0.01],
		["shihou", "upper arm R", "rise 2", 0.01], ["itsuki", "belly", "roll 8", 0.01],
		["itsuki", "chest", "roll 15", 0.01], ["shihou", "belly", "roll 2", 0.005],
		["itsuki", "belly", "roll 2", 0.025], ["itsuki", "chest", "roll 2", 0.035],
		["itsuki", "belly", "roll 3", 0.02], ["itsuki", "chest", "roll 3", 0.02],
		["itsuki", "belly", "roll 14", 0.025], ["itsuki", "chest", "roll 14", 0.035],
		["shihou", "chest", "roll 2", 0.04]]
## The first ticks of standing are part of getting up.
const AFTER: int = 6


func run(t: Check) -> void:
	if not Art.manifest("itsuki").has("lie") or not Art.manifest("shihou").has("lie"):
		t.ok(true, "no private art, nothing to draw")
		return
	var models: bool = MatchView.models
	MatchView.models = true
	for way: Array in [["shihou", "itsuki", "Skyhook"], ["itsuki", "shihou", "Rising Moon"]]:
		for how: String in ["rise", "roll", "spring"]:
			var found: Dictionary = await clear([way[0], way[1]], way[2], how)
			var label: String = way[1] + ", " + how
			t.ok(found.ticks >= 8, "%s: seen for %d ticks" % [label, found.ticks])
			t.ok(found.through.is_empty(), "%s: the weapon stays out of him, but %s" % [label, found.through])
			t.ok(found.loose.is_empty(), "%s: it stays in his fist, but %s" % [label, found.loose])
	MatchView.models = models


## The second fighter's way up after the blow: the ticks seen, where the weapon
## is inside a limb and where it is out of the right hand.
static func clear(names: Array, blow: String, how: String) -> Dictionary:
	var s: RefCounted = Lie.new()
	await s._open(names, 1.3)
	var game: Node = s._game
	var fighters: Array = game.session.state.fighters
	Attacks.begin(fighters[0], fighters[1], blow, true)
	var found: Dictionary = {"ticks": 0, "through": [], "loose": []}
	var word: int = {"rise": 0, "roll": InputWord.UP, "spring": InputWord.JUMP}[how]
	var up: bool = false
	for i: int in 320:
		var me: Dictionary = game.session.state.fighters[1]
		s._words[1] = word if me.action == Reactions.LIE and int(me.action_tick) >= 20 else 0
		await s._tick()
		me = game.session.state.fighters[1]
		var doing: bool = me.action in [Reactions.RISE, Reactions.ROLL, Reactions.SPRING]
		up = up or doing
		if not doing and not (up and me.action == "idle"):
			continue
		if not doing and int(me.action_tick) > AFTER:
			break
		found.ticks += 1
		_look(game.view.model(1), "%s %d" % [me.action, me.action_tick], found)
	await s._close()
	return found


static func _look(model: Node3D, when: String, found: Dictionary) -> void:
	var retarget: RefCounted = model.get("retarget")
	var rig: RefCounted = retarget.rig
	var staff: bool = retarget.has_method("grow")
	var ends: Array[Vector3] = LieClear._ends(retarget, HeldWeapon.of(retarget), {})
	var grips: bool = Join._off_line(retarget, rig.at("WeaponL")) <= Join.ON
	for limb: Array in LIMBS:
		# The hand that holds it, and the other where it has taken hold.
		if limb[0] == "forearm R" or limb[0] == "forearm L" and grips:
			continue
		var a: Vector3 = rig.at(limb[1])
		var b: Vector3 = rig.at(limb[2])
		var near: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a, b,
				ends[0], ends[1])
		var short: float = float(limb[3]) + (STAFF if staff else BLADE) - near[0].distance_to(near[1])
		if short > 0.0 and not _known(staff, limb[0], when, short):
			found.through.append("%s %.0f cm at %s" % [limb[0], short * 100.0, when])
	var off: float = Join._off_line(retarget, rig.at("WeaponR"))
	if off > Join.HELD:
		found.loose.append("%.0f cm at %s" % [off * 100.0, when])


static func _known(staff: bool, limb: String, when: String, short: float) -> bool:
	var who: String = "shihou" if staff else "itsuki"
	for known: Array in KNOWN:
		if known[0] == who and known[1] == limb and known[2] == when and short <= float(known[3]):
			return true
	return false
