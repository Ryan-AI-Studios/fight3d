# Where a light blow lands shows: which part goes first, which way, how far,
# and that he is back before he can act. Read from the turns alone, which are
# what struck.gd lays on the joints.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Attacks := preload("res://sim/attacks.gd")
const Loader := preload("res://data/loader.gd")
const Struck := preload("res://view/model/struck.gd")

const HEAD: Array[String] = ["yaw", "roll", "pitch"]


# A body that strikes with whatever it is told to.
class Striker extends Node3D:
	var at := Vector3.ZERO

	func strikers(_move: Dictionary) -> Array:
		return [[at, at]]


func run(t: Check) -> void:
	var rules: Dictionary = Loader.load_rules(["itsuki", "shihou"]).rules
	for who: int in 2:
		var moves: Dictionary = rules.fighters[who].moves
		for name: String in moves:
			var move: Dictionary = moves[name]
			if move.on_hit == "stagger" and not move.kind in ["beam", "projectile"] \
					and int(move.get("scene", 0)) == 0:
				_light(t, rules, who, name, move)
	_guarded(t, rules)
	_again(t, rules)
	_copy(t, rules)


# A second blow a tick after the first, as a stone copy's beside its owner's.
func _again(t: Check, rules: Dictionary) -> void:
	var struck: Struck = _taken(rules, 0, _first(rules, 0, "high"), 1.0, 0, 20, 1.0)
	var body := Striker.new()
	var other := {"who": 0, "attack": _first(rules, 0, "low"), "attack_tick": 3, "long": 0}
	var fighter := {"action": "stagger", "stun": 20, "facing": 0, "reeled_by": "", "parried": 0}
	struck.see(fighter, 0.0, other, body, rules)
	t.equal(struck.kind, Struck.LEG, "a blow a tick after another is a new one")
	body.free()


# The copy lands while its owner does nothing, or something else.
func _copy(t: Check, rules: Dictionary) -> void:
	var who: int = 1
	for doing: String in ["", _first(rules, who, "low")]:
		var struck := Struck.new()
		var body := Striker.new()
		var other := {"who": who, "attack": doing, "attack_tick": 3, "long": 0, "echo_hit": 0,
				"echo_move": _first(rules, who, "high"), "echo_long": 0}
		var fighter := {"action": "idle", "stun": 20, "facing": 0, "reeled_by": "", "parried": 0}
		struck.see(fighter, 0.0, other, body, rules)
		fighter.action = "stagger"
		other.echo_hit = 1
		struck.see(fighter, 3.0, other, body, rules)
		t.equal(struck.kind, Struck.FACE, "a copy's blow is read from its own strike")
		body.free()


# The first light strike of a height that is not a rising one.
func _first(rules: Dictionary, who: int, height: String) -> String:
	var moves: Dictionary = rules.fighters[who].moves
	for name: String in moves:
		var move: Dictionary = moves[name]
		if move.on_hit == "stagger" and move.height == height and not Struck.RISING.has(name) \
				and move.kind in ["horizontal", "vertical", "kick"]:
			return name
	return ""


# The striker's blade going toward world +z or -z, and the one struck facing.
func _taken(rules: Dictionary, who: int, name: String, toward: float, facing: int,
		stun: int, time: float, action: String = "stagger") -> Struck:
	var struck := Struck.new()
	var body := Striker.new()
	var other := {"who": who, "attack": name, "attack_tick": 1, "long": 0}
	var fighter := {"action": "idle", "stun": stun, "facing": facing, "reeled_by": "",
			"parried": 0}
	struck.see(fighter, 0.0, other, body, rules)
	body.at = Vector3(0.0, 1.5, toward)
	other.attack_tick = 2
	fighter.action = action
	struck.see(fighter, time, other, body, rules)
	body.free()
	return struck


func _light(t: Check, rules: Dictionary, who: int, name: String, move: Dictionary) -> void:
	var stun: int = int(move.hit_stun)
	var label: String = "%s of %d" % [name, who]
	var right: Struck = _taken(rules, who, name, 1.0, 0, stun, 4.0)
	var kind: int = Struck.CHIN if Struck.RISING.has(name) else (Struck.FACE if move.height == "high" \
			else (Struck.LEG if move.height == "low" else Struck.BODY))
	t.equal(right.kind, kind, label + ": its kind")
	var out: Dictionary = _seen(right)
	var head: float = 0.0
	for tick: int in 5:
		head = maxf(head, rad_to_deg(absf(float(_seen(_taken(rules, who, name, 1.0, 0, stun, tick)).yaw))))
	match kind:
		Struck.FACE:
			t.ok(head > 45.0 * right.size and head <= 60.0, label + ": round by %.0f" % head)
			t.ok(out.yaw < 0.0, label + ": the way the blade goes")
			t.ok(_taken(rules, who, name, -1.0, 0, stun, 4.0).turns().yaw > 0.0,
					label + ": and the other way for the other")
			# Turned about, the same travel in the world is the other side of him.
			t.ok(_taken(rules, who, name, 1.0, 2048, stun, 4.0).turns().yaw > 0.0,
					label + ": read in his own frame")
		Struck.CHIN:
			t.ok(rad_to_deg(out.pitch) > 30.0 * right.size and rad_to_deg(out.pitch) <= 40.0,
					label + ": back by %.0f" % rad_to_deg(out.pitch))
		Struck.BODY:
			t.ok(rad_to_deg(-out.lean) > 20.0 * right.size, label + ": folds %.0f" % rad_to_deg(-out.lean))
		Struck.LEG:
			t.ok(out.down > 0.1 * right.size, label + ": the knee gives")
	# The head is well on its way home while the shoulders are still round.
	if kind in [Struck.FACE, Struck.CHIN] and stun > 12:
		var key: String = "yaw" if kind == Struck.FACE else "pitch"
		var peak: float = absf(float(_seen(_taken(rules, who, name, 1.0, 0, stun, 3.0))[key]))
		var late: float = absf(float(_seen(_taken(rules, who, name, 1.0, 0, stun, 9.0))[key]))
		t.ok(late <= 0.5 * peak, label + ": at 9 the head keeps %.0f of %.0f"
				% [rad_to_deg(late), rad_to_deg(peak)])
	# The freeze shows a third of it.
	var still: Dictionary = _seen(_taken(rules, who, name, 1.0, 0, stun, -1.0))
	var full: Dictionary = _seen(_taken(rules, who, name, 1.0, 0, stun, 3.0))
	# These leave later by design, or only undo the stagger's own lean, and have
	# nothing yet in the freeze.
	var later: Array = {Struck.FACE: ["turn"], Struck.CHIN: ["lean", "back"],
			Struck.BODY: ["pitch"], Struck.LEG: ["lean"]}.get(kind, [])
	for key: String in full:
		if absf(full[key]) <= 0.05:
			continue
		if kind == Struck.BODY and key == "lean":
			# Its full turn also takes out the stagger's own lean.
			t.ok(still[key] < -0.02, label + ": folding already at contact")
		elif key in later:
			t.ok(absf(still[key]) < 0.001, label + ": nothing yet at contact, " + key)
		else:
			t.ok(absf(still[key] / full[key] - 1.0 / 3.0) < 0.02, label + ": a third at contact, " + key)
	var home: Dictionary = _taken(rules, who, name, 1.0, 0, stun, stun - 1.0).turns()
	for key: String in home:
		t.ok(absf(home[key]) < 0.001, label + ": %s home before he acts" % key)
	var before: Dictionary = _seen(_taken(rules, who, name, 1.0, 0, stun, -1.0))
	var step: float = 0.0
	for tick: int in stun:
		var now: Dictionary = _seen(_taken(rules, who, name, 1.0, 0, stun, tick))
		for key: String in HEAD:
			step = maxf(step, rad_to_deg(absf(float(now[key]) - float(before[key]))))
		before = now
	t.ok(step <= 25.0, label + ": the head moves %.0f a tick at most" % step)


# The turns with the head's as it is seen, the shoulders under it counted in.
static func _seen(struck: Struck) -> Dictionary:
	var out: Dictionary = struck.turns()
	out.yaw += out.turn
	if struck.kind == Struck.CHIN:
		out.pitch += out.lean
	return out


func _guarded(t: Check, rules: Dictionary) -> void:
	for who: int in 2:
		var moves: Dictionary = rules.fighters[who].moves
		for name: String in moves:
			var move: Dictionary = moves[name]
			if move.kind in ["beam", "projectile"] or int(move.get("scene", 0)) > 0:
				continue
			var out: Dictionary = _taken(rules, who, name, 1.0, 0, 20, 3.0, "blockstun").turns()
			var nod: float = 0.0
			for key: String in out:
				nod = maxf(nod, absf(out[key]))
			if move.height == "high":
				t.ok(nod > 0.0 and rad_to_deg(nod) <= 8.1, name + ": a small nod")
			else:
				t.ok(nod == 0.0, name + ": nothing behind a guard")
