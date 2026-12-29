# Turns one tick's simulation events into the events effects.play() takes. The
# strength of a move and the style and color of a fighter are chosen here.
extends RefCounted

const Units := preload("res://view/units.gd")
const Look := preload("res://view/effects/look.gd")
const AttackPose := preload("res://view/attack_pose.gd")
const MatchView := preload("res://view/match_view.gd")
const ThrowView := preload("res://view/throw_view.gd")

## Itsuki is drawn in two blues so that two of him can be told apart.
const STYLES: Dictionary = {"Itsuki": Look.Style.ANIME, "Shihou": Look.Style.DONGHUA}
## Damage of the lightest move, which strength starts from.
const LIGHTEST: float = 30.0
const THROWN: Dictionary = {"height": "mid", "kind": "throw", "direction": "", "on_hit": "knockdown"}
## Meters from the middle of the one hit to where the blow meets them.
const SURFACE: float = AttackPose.SURFACE
## Pale stone, for what the staff sheds as it grows.
const STONE := Color(0.82, 0.8, 0.74)
## The stone copy's own spark: darker and thinner, so that over its pale body it
## is not one flash more.
const ECHO_SPARK := Color(0.41, 0.4, 0.37, 0.5)
## How high the upright staff can be struck, in meters.
const STAFF_LOW: float = 0.15
const STAFF_HIGH: float = 1.7


## How strong a blow looks, 0 to 1. Only damage the rules call heavy reaches
## 0.6, where effects start to use their heavy look.
static func strength(damage: int, rules: Dictionary) -> float:
	var heavy: float = rules.combat.heavy_damage
	if damage < int(heavy):
		return clampf(remap(damage, LIGHTEST, heavy - 1.0, 0.1, 0.5), 0.05, 0.5)
	return clampf(remap(damage, heavy, 100.0, 0.65, 1.0), 0.65, 1.0)


static func _whose(event: Dictionary) -> Array:
	return [event.who, event.get("echo", false)]


## The sim's events are only read; new dictionaries are returned.
static func read(events: Array, state: Dictionary, rules: Dictionary) -> Array:
	# One contact sends counter, hit and launch or knockdown together. A copy's
	# blow is its own contact, not its owner's.
	var countered: Array[Array] = []
	var thrown: Array[Array] = []
	for event: Dictionary in events:
		if event.kind == "counter":
			countered.append(_whose(event))
		elif event.kind == "launch":
			thrown.append(_whose(event))
	var result: Array = []
	for event: Dictionary in events:
		var kind: String = event.kind
		# A copy's blow trails no weapon of its owner's.
		if kind == "swing" and event.get("echo", false):
			continue
		match kind:
			"swing", "block", "counter":
				result.append(_blow(event, state, rules, events))
			"hit":
				if not countered.has(_whose(event)) and not thrown.has(_whose(event)):
					result.append(_blow(event, state, rules, events))
			"deflected":
				result.append(_deflected(event, state, rules))
			"escape":
				result.append(_clash(event, state, rules))
			"grab":
				result.append(_grip(event, state, rules))
			"launch":
				var blow: Dictionary = _blow(event, state, rules, events)
				blow.flash = not countered.has(_whose(event))
				result.append(blow)
			"knockdown":
				# One a scene has already laid down has nothing left to fall.
				if state.fighters[1 - int(event.who)].action != "lie":
					result.append(_blow(event, state, rules, events))
			"land", "dash":
				result.append(_dust(event, state, rules))
			"staff_grow":
				result.append(_grow(event, state, rules))
			"beam":
				result.append(_shot(event, state, rules))
			"shot_deflected":
				result.append(_shot_turned(event, state, rules))
			"projectile_gone":
				result.append(_spent(event, state, rules))
			"beam_clash":
				result.append(_beams_met(event, state, rules))
	return result


static func style(who: int, state: Dictionary, rules: Dictionary) -> int:
	return STYLES.get(rules.fighters[state.fighters[who].who].name, Look.Style.ANIME)


static func color(who: int, state: Dictionary, rules: Dictionary) -> Color:
	var fighter: String = rules.fighters[state.fighters[who].who].name
	if fighter == "Itsuki":
		return MatchView.COLORS[who]
	return Look.SIGNATURES[style(who, state, rules)].lightened(0.25 * who)


static func _base(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var who: int = event.who
	return {"kind": event.kind, "id": event.id, "who": who, "style": style(who, state, rules),
			"color": color(who, state, rules)}


# Stone dust and a glint as the staff runs out. Whoever draws it knows where its
# end is; until then it is at his chest.
static func _grow(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var fighter: Dictionary = state.fighters[event.who]
	result.kind = "grow"
	result.color = STONE
	result.direction = Vector3.UP
	result.position = Units.point(fighter.x, fighter.y, fighter.z) + Vector3.UP \
			* float(rules.fighters[fighter.who].height) / Units.METER * 0.7
	return result


# Gold, where the two blades meet. Its "who" is the one who deflected.
static func _deflected(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var defender: Dictionary = state.fighters[event.who]
	var attacker: Dictionary = state.fighters[1 - int(event.who)]
	var forward := Vector3(float(int(attacker.x) - int(defender.x)), 0.0,
			float(int(attacker.z) - int(defender.z))).normalized()
	result.kind = "deflect"
	result.strength = 0.7
	result.direction = forward
	result.position = Units.point(event.x, event.y, event.z) + forward * SURFACE * 2.0 \
			+ Vector3.UP * 0.3
	return result


# A broken throw: the two knock each other off, between them.
static func _clash(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var first: Dictionary = state.fighters[0]
	var second: Dictionary = state.fighters[1]
	var from: Vector3 = Units.point(first.x, first.y, first.z)
	var to: Vector3 = Units.point(second.x, second.y, second.z)
	result.kind = "block"
	result.strength = 0.3
	result.direction = (to - from).normalized()
	result.position = (from + to) * 0.5 + Vector3.UP * 1.2
	return result


# A small flash where the hand takes hold, at the collar drawn up to it.
static func _grip(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var holder: Dictionary = state.fighters[event.who]
	var held: Dictionary = state.fighters[1 - int(event.who)]
	var from: Vector3 = Units.point(holder.x, holder.y, holder.z)
	var to: Vector3 = ThrowView.drawn_up(from, Units.point(held.x, held.y, held.z), 1.0)
	result.kind = "hit"
	result.strength = 0.05
	result.direction = (to - from).normalized()
	result.position = from.lerp(to, 0.75) \
			+ Vector3.UP * float(rules.fighters[held.who].height) / Units.METER * 0.68
	return result


# Where the copy stood to strike. Cleared on the tick its blow landed, it has
# left its place with the event that says so.
static func _copy_at(owner: Dictionary, who: int, events: Array) -> Vector3:
	for event: Dictionary in events:
		if event.kind == "echo_gone" and int(event.who) == who:
			return Units.point(event.x, 0, event.z)
	return Units.point(owner.echo_x, 0, owner.echo_z)


static func _blow(event: Dictionary, state: Dictionary, rules: Dictionary,
		events: Array) -> Dictionary:
	var who: int = event.who
	var attacker: Dictionary = state.fighters[who]
	var target: Dictionary = state.fighters[1 - who]
	# A throw is no move of the fighter's list; it lands on the body's middle.
	var move: Dictionary = THROWN if event.move == "Throw" \
			else rules.fighters[attacker.who].moves[event.move]
	var height: float = float(rules.fighters[target.who].height) / Units.METER
	# A copy strikes from where it stands, with nothing of its owner's weapon.
	var copied: bool = event.get("echo", false)
	var from: Vector3 = _copy_at(attacker, who, events) if copied \
			else Units.point(attacker.x, attacker.y, attacker.z)
	var stands: Vector3 = Units.point(target.x, target.y, target.z)
	var forward := Vector3(stands.x - from.x, 0.0, stands.z - from.z)
	forward = forward.normalized() if forward.length() > 0.001 else Vector3.RIGHT
	var result: Dictionary = _base(event, state, rules)
	result.move = event.move
	result.echo = event.get("echo", false)
	if move.kind == "beam" and event.kind in ["hit", "counter"]:
		result.kind = "pierced"
	elif int(move.get("scene", 0)) > 0 and event.kind in ["hit", "counter"]:
		# Its scene has shown its own: this one draws nothing.
		result.kind = "held"
	# A throw strikes when the back meets the floor, not at the grip.
	result.lands = event.move == "Throw"
	# By the move and not by what a combo leaves of it, as the hit's freeze is.
	result.strength = strength(int(move.get("damage", rules.combat.throw_damage)), rules)
	result.direction = travel(move, forward)
	result.target = stands
	# A copy's blow follows its owner's within the same second: a small calm
	# spark, so that the two are not two flashes.
	if result.echo and event.kind != "swing":
		result.strength = 0.05
		result.kind = "hit" if event.kind in ["counter", "launch"] else result.kind
		result.calm = true
		result.color = ECHO_SPARK
	if event.kind == "swing":
		result.position = from + Vector3.UP * 1.1
		result.duration = float(move.live) / 60.0
		result.foot = move.kind == "kick"
		return result
	# The event's height is the target's middle; the blow lands where it aims.
	var at: Vector3 = Units.point(event.x, event.y, event.z)
	at.y += height * (float(AttackPose.AIM[move.height]) - 0.5)
	result.position = at - forward * SURFACE
	# One knocked off his staff is not where he is struck: the staff is.
	if int(target.off_perch) != 0 and target.action == "fall":
		result.position = stands + Vector3.UP * clampf(height * float(AttackPose.AIM[move.height]),
				STAFF_LOW, STAFF_HIGH) - forward * 0.03
		result.on_staff = true
	return result


## The way a blow travels. forward is from the attacker to the one attacked.
static func travel(move: Dictionary, forward: Vector3) -> Vector3:
	# A horizontal cut comes round from the attacker's right.
	var left := Vector3(forward.z, 0.0, -forward.x)
	if move.on_hit == "launch":
		return (forward * 0.5 + Vector3.UP).normalized()
	match String(move.kind):
		"horizontal":
			return (forward + left * 0.6).normalized()
		"vertical":
			return (forward * 0.7 + Vector3.DOWN * 0.7).normalized()
	if move.direction == "up":
		return (forward + Vector3.UP * 0.6).normalized()
	return forward


static func _dust(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	result.position = Units.point(event.x, event.y, event.z)
	var fighter: Dictionary = state.fighters[event.who]
	# A jump lands lightly, a launched body hard, and a dash barely stirs.
	var launched: bool = fighter.action == "lie"
	result.strength = 0.0 if event.kind == "dash" else (0.7 if launched else 0.2)
	result.kind = "land"
	return result


# The flash at the hands as a beam leaves them.
static func _shot(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var fighter: Dictionary = state.fighters[event.who]
	var angle: float = Units.radians(fighter.facing)
	result.kind = "muzzle"
	result.direction = Vector3(cos(angle), 0.0, sin(angle))
	result.position = Units.point(event.x, event.y, event.z) + result.direction * 0.5 \
			+ Vector3.UP * float(rules.fighters[fighter.who].height) / Units.METER * 0.62
	return result


# Gold at the one who deflected, as for a blade.
static func _shot_turned(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var me: Dictionary = state.fighters[event.who]
	var other: Dictionary = state.fighters[1 - int(event.who)]
	var toward: Vector3 = (Units.point(other.x, 0, other.z) - Units.point(me.x, 0, me.z)).normalized()
	result.kind = "deflect"
	result.strength = 0.6
	result.direction = toward
	result.position = Units.point(me.x, me.y, me.z) + toward * 0.45 + Vector3.UP * 0.9
	return result


# The wind scattering where it ends.
static func _spent(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	result.kind = "block"
	result.strength = 0.1
	result.direction = Vector3.RIGHT
	result.position = Units.point(event.x, event.y, event.z)
	return result


static func _beams_met(event: Dictionary, state: Dictionary, rules: Dictionary) -> Dictionary:
	var result: Dictionary = _base(event, state, rules)
	var first: Dictionary = state.fighters[0]
	var at: Vector3 = Units.point(event.x, event.y, event.z)
	# It belongs to neither: white, with each one's color on their side.
	result.kind = "clash"
	result.color = color(0, state, rules)
	result.other = color(1, state, rules)
	result.strength = 1.0
	result.direction = (at - Units.point(first.x, first.y, first.z)).normalized()
	result.position = at + Vector3.UP * 1.1
	return result
