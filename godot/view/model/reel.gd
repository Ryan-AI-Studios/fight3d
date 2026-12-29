# How a heavy blow that staggers is taken, by the way it came in: driven down
# from above, wrenched round from the side, folded over in the middle, or a leg
# knocked from under him. It bends the stand-in's joints; the catching steps
# back are chase_step.gd's.
extends RefCounted

const KINDS: Dictionary = {
	"Falling Leaf": "above", "Heaven Splitter": "above", "Storm Lunge": "above",
	"Double Drop": "above", "Mountain Fall": "above", "Felled Tree": "above",
	"Turning Tide": "side", "Tumbling Swing": "side",
	"Shoulder Roll": "middle", "Vaulting Kick": "middle",
	"Root Splitter": "leg",
}
## Ticks to be bent right over, and the share of the stagger after which he has
## begun to come up.
const HIT: float = 3.0
const HELD: float = 0.5
## Ticks the head comes after the trunk.
const LATE: float = 3.0

var kind: String = ""
var _time: float = 0.0
var _length: float = 1.0


## fighter is the state drawn and time its action tick.
func see(fighter: Dictionary, time: float) -> void:
	var by: String = fighter.reeled_by if fighter.action == "stagger" else ""
	kind = KINDS.get(by, "")
	_time = time
	_length = maxf(float(fighter.stun), 1.0)


func _amount(time: float) -> float:
	# Folded round a blow to the middle he stays so a little before he comes up.
	var hit: float = 2.0 * HIT if kind == "middle" else HIT
	# Always before the end, or a short stagger would turn the ramp round.
	var held: float = minf(14.0 if kind == "middle" else _length * HELD, maxf(_length - 2.0, 0.0))
	return smoothstep(0.0, hit, time) * (1.0 - smoothstep(held, maxf(_length - 1.0, held + 1.0), time))


func into(joints: Dictionary) -> void:
	if kind == "":
		return
	var now: float = _amount(_time)
	var late: float = _amount(_time - LATE)
	var down := Vector3.ZERO
	var trunk := Basis.IDENTITY
	var head := Basis.IDENTITY
	# x is ahead and z to his right; a turn about z by less than 0 bows him.
	match kind:
		"above":
			down = Vector3(-0.04, -0.24, 0.0) * now
			trunk = Basis(Vector3.BACK, -0.45 * now)
			head = Basis(Vector3.BACK, -0.6 * now)
		"side":
			down = Vector3(0.0, -0.08, 0.06) * now
			trunk = Basis(Vector3.UP, -0.9 * now) * Basis(Vector3.RIGHT, 0.2 * now)
			head = Basis(Vector3.UP, 0.9 * (now - late))
		"middle":
			# Hips back as the chest goes forward, so he stays over his feet.
			down = Vector3(-0.2, -0.15, 0.0) * now
			trunk = Basis(Vector3.BACK, -0.85 * now)
			head = Basis(Vector3.BACK, -0.45 * now)
		"leg":
			# The leading left knee all but touches the floor.
			down = Vector3(0.04, -0.48, -0.1) * now
			trunk = Basis(Vector3.BACK, -0.2 * now) * Basis(Vector3.RIGHT, -0.3 * now)
			head = Basis(Vector3.BACK, -0.2 * late)
	var pivot: Vector3 = (joints.hips as Transform3D).origin
	# The staff and the arms that hold it go with his trunk.
	for key: String in ["hips", "trunk", "head", "sword", "staff"]:
		if not joints.has(key):
			continue
		var at: Transform3D = joints[key]
		if key != "hips":
			at = Transform3D(trunk, pivot - trunk * pivot) * at
		if key == "head":
			at.basis = head * at.basis
		at.origin += down
		joints[key] = at
	joints.off_hand = trunk * ((joints.off_hand as Vector3) - pivot) + pivot + down
	if kind == "middle":
		# The free arm goes across his belly.
		joints.off_hand = (joints.off_hand as Vector3).lerp(
				pivot + down + Vector3(0.2, 0.12, 0.08), now)
	for key: String in ["shoulders", "elbows"]:
		if joints.has(key):
			var points: Array = (joints[key] as Array).duplicate()
			for i: int in points.size():
				points[i] = trunk * ((points[i] as Vector3) - pivot) + pivot + down
			joints[key] = points
	var legs: Array = (joints.legs as Array).duplicate()
	for i: int in 2:
		legs[i] = (legs[i] as Vector3) + down
	joints.legs = legs
	if kind == "side":
		# One foot crosses the other as he is carried round.
		var step: float = clampf((_time - 2.0) / 12.0, 0.0, 1.0)
		var ankles: Array = (joints.ankles as Array).duplicate()
		ankles[0] = (ankles[0] as Vector3) + Vector3(-0.1, 0.09, 0.28) * sin(PI * step)
		joints.ankles = ankles
