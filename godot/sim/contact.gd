# Whether an attack lands on this tick, and whether it is blocked. Nothing is
# changed here, so both fighters are judged from the same moment.
extends RefCounted

const InputWord := preload("res://sim/input_word.gd")
const Intent := preload("res://sim/intent.gd")
const Actions := preload("res://sim/actions.gd")
const Attacks := preload("res://sim/attacks.gd")
const Reactions := preload("res://sim/reactions.gd")
const Shapes := preload("res://sim/shapes.gd")
const Deflect := preload("res://sim/deflect.gd")
const Throws := preload("res://sim/throws.gd")
const Perch := preload("res://sim/perch.gd")


## {} or {"attacker", "move", "blocked", "deflected", "counter"}.
static func find(state: Dictionary, rules: Dictionary, index: int) -> Dictionary:
	var attacker: Dictionary = state.fighters[index]
	var target: Dictionary = state.fighters[1 - index]
	if attacker.attack == "" or int(attacker.hit) != 0 or not is_live(attacker, rules):
		return {}
	var move: Dictionary = Attacks.move_of(attacker, rules)
	# A projectile's own contact is found where it has flown to.
	if move.kind == "projectile" or not can_touch(target, rules, move) \
			or not touches(attacker, target, rules, move):
		return {}
	var contact: Dictionary = judge(attacker, target, rules, move)
	contact.attacker = index
	return contact


## Whether this target can be hit by this move at all, wherever it is.
static func can_touch(target: Dictionary, rules: Dictionary, move: Dictionary) -> bool:
	return not Reactions.is_down(target.action) \
			and int(target.combo_hits) < int(rules.combat.combo_hit_limit) \
			and _height_allows(target, rules, move) \
			and not (Perch.is_up(target, rules) and Perch.misses(move))


static func touches(attacker: Dictionary, target: Dictionary, rules: Dictionary,
		move: Dictionary) -> bool:
	return Shapes.touches(move.kind, move.reach, move.cover, attacker.facing,
			int(target.x) - int(attacker.x), int(target.z) - int(attacker.z),
			rules.movement.body_radius, move.from)


## What a move that has reached the target does. Nothing turns a beam aside.
static func judge(attacker: Dictionary, target: Dictionary, rules: Dictionary,
		move: Dictionary) -> Dictionary:
	var deflected: bool = move.kind != "beam" and Deflect.catches(target, attacker, rules.combat)
	var blocked: bool = not deflected and _blocks(target, move)
	var starting: bool = target.attack != "" \
			and int(target.attack_tick) < int(Attacks.move_of(target, rules).start) \
			or target.action == Throws.REACH \
			and int(target.action_tick) < int(rules.combat.throw_start)
	return {"move": move, "blocked": blocked, "deflected": deflected,
			"counter": not blocked and not deflected and starting}


static func is_live(fighter: Dictionary, rules: Dictionary) -> bool:
	var move: Dictionary = Attacks.move_of(fighter, rules)
	var tick: int = fighter.attack_tick
	return tick >= int(move.start) and tick < int(move.start) + int(move.live)


## Holding the body low: a duck, a low guard, or a kick that ducks under highs.
static func is_ducking(fighter: Dictionary, rules: Dictionary) -> bool:
	match String(fighter.action):
		Actions.DUCK:
			return true
		Reactions.BLOCKSTUN:
			return int(fighter.word) & InputWord.GUARD != 0 and int(fighter.held) & Intent.DOWN != 0
		Attacks.ACTION:
			var move: Dictionary = Attacks.move_of(fighter, rules)
			return int(move.low_profile) != 0 \
					and int(fighter.attack_tick) >= int(rules.combat.low_profile_from) \
					and int(fighter.attack_tick) < int(move.start) + int(move.live)
	return false


# A launched fighter has no heights, only a window its middle must be in. One
# who jumps or hops is also in that window, but still jumps over lows.
static func _height_allows(target: Dictionary, rules: Dictionary, move: Dictionary) -> bool:
	var combat: Dictionary = rules.combat
	var feet: int = target.y
	if target.action != Reactions.LAUNCHED:
		if move.height == "low" and feet >= int(combat.low_clear_height):
			return false
		if move.height == "high" and is_ducking(target, rules):
			return false
		# A jump goes over a projectile from this height. No duck gets under one.
		var cleared: int = move.get("cleared", 0)
		if cleared > 0 and feet >= cleared:
			return false
		if feet <= 0:
			return true
	var middle: int = feet + (int(rules.fighters[target.who].height) >> 1)
	var top: int = combat.body_high_launcher if move.on_hit == "launch" or move.direction == "up" \
			else combat.body_high
	return middle >= int(combat.body_low) and middle <= top


# Standing guard stops high and mid, ducking guard stops low. No guard in the air.
static func _blocks(target: Dictionary, move: Dictionary) -> bool:
	if int(target.word) & InputWord.GUARD == 0 or int(target.y) > 0:
		return false
	var low: bool = false
	match String(target.action):
		Actions.GUARD:
			pass
		Actions.DUCK:
			low = true
		Reactions.BLOCKSTUN:
			low = int(target.held) & Intent.DOWN != 0
		_:
			return false
	return (move.height == "low") == low
