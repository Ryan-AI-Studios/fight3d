# The poses of throws and Deflect, in the shape attack_pose.gd describes. A
# reach for a throw shows an open hand held out and the sword held back, which
# no attack does. A Deflect that is up and one that has missed look unlike each
# other and unlike a guard.
extends RefCounted


## A throw or Deflect action over the guard pose. Others are left as they are.
static func shape(pose: Dictionary, action: String, time: float, rules: Dictionary,
		height: float) -> void:
	var combat: Dictionary = rules.combat
	match action:
		"throw":
			_reach(pose, height, clampf(time / (float(combat.throw_start) * 0.6), 0.0, 1.0))
		"holding":
			_reach(pose, height, 1.0)
		"held":
			# Pulled in by the collar, the sword still in one hand.
			pose.lean = 0.12
			pose.hand = Vector3(0.0, height * 0.45, 0.42)
			pose.blade = Vector3(-0.3, -0.25, 0.9)
		"toss":
			_reach(pose, height, 1.0)
		"broke":
			pose.lean = -0.3
			pose.legs = [Vector2(0.5, -0.5), Vector2(-0.45, -0.3)]
		"deflect":
			if time <= float(combat.deflect_last) + 0.5:
				up(pose, height)
			else:
				_missed(pose, height)


## The blade held high and slanted, ready to turn a strike aside.
static func up(pose: Dictionary, height: float) -> void:
	pose.lean = 0.02
	pose.hand = Vector3(0.45, height * 0.72, 0.3)
	pose.blade = Vector3(0.15, 0.45, -0.9)


# Caught nothing: the sword has dropped past and the body follows it.
static func _missed(pose: Dictionary, height: float) -> void:
	pose.lean = 0.35
	pose.hand = Vector3(0.5, height * 0.38, -0.25)
	pose.blade = Vector3(0.45, -0.75, -0.5)


static func _reach(pose: Dictionary, height: float, part: float) -> void:
	pose.lean = lerpf(float(pose.get("lean", 0.0)), 0.35, part)
	var from: Vector3 = pose.hand
	pose.hand = from.lerp(Vector3(-0.1, height * 0.45, 0.35), part)
	pose.blade = (pose.blade as Vector3).lerp(Vector3(-0.8, -0.3, 0.5), part)
	# At the collar, never the face, of a shorter one as well.
	pose.off_hand = from.lerp(Vector3(0.78, height * 0.64, -0.12), part)
	pose.balance = part


## Ticks a deflected sword takes to be knocked from the cut into the stagger.
const KNOCK: float = 7.0


## A deflected cut's sword swings back from where it was stopped, up and over,
## and does not jump. swung is the hand and blade it was stopped with.
static func knocked(pose: Dictionary, swung: Array, time: float) -> void:
	if swung.is_empty() or time >= KNOCK:
		return
	var part: float = smoothstep(0.0, 1.0, maxf(time, 0.0) / KNOCK)
	var rest: Vector3 = (pose.blade as Vector3).normalized()
	# By way of up and back, so that it never cuts through the floor or the body.
	var high: Vector3 = Vector3(-0.5, 0.8, 0.4).normalized()
	var from: Vector3 = swung[1]
	pose.blade = from.slerp(high, part * 2.0) if part < 0.5 else high.slerp(rest, part * 2.0 - 1.0)
	pose.hand = (swung[0] as Vector3).lerp(pose.hand, part)


## The free hand on the other's collar, while the sword hand stays back. chest
## is where the other's chest or middle is drawn.
static func grip(pose: Dictionary, chest: Vector3, height: float) -> void:
	if chest == Vector3.INF:
		return
	var shoulder := Vector3(0.05, height * 0.75, -0.1)
	var collar: Vector3 = chest + Vector3(-0.1, 0.0, 0.0)
	pose.off_hand = shoulder + (collar - shoulder).limit_length(height * 0.42)
	pose.balance = 1.0

