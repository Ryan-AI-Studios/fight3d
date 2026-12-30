# A body on its back lies as a person would, not as a plank: one knee bent and
# the head turned a little. The stand-in's joints are changed before they are
# copied, so only the model shows it.
extends RefCounted

## How far the bent leg's ankle comes toward its hip, as a share of the leg.
const DRAWN_UP: float = 0.32
const KNEE_RISE: float = 0.3
const HEAD_TURN: float = 0.55


## How much of the pose this state wants, from 0 to 1.
static func amount(action: String, time: float) -> float:
	match action:
		"lie":
			return 1.0
		"fall":
			return clampf((time - 12.0) / 12.0, 0.0, 1.0)
		"rise", "spring":
			return clampf(1.0 - time / 8.0, 0.0, 1.0)
	return 0.0


static func ease_in(joints: Dictionary, weight: float) -> void:
	if weight <= 0.0:
		return
	var hip: Vector3 = joints.legs[0]
	var ankle: Vector3 = joints.ankles[0]
	var drawn: Vector3 = ankle.lerp(hip, DRAWN_UP)
	drawn.y = ankle.y
	# Copies, or drawing one tick twice would draw the foot further each time.
	var ankles: Array = (joints.ankles as Array).duplicate()
	var knees: Array = (joints.knees as Array).duplicate()
	ankles[0] = ankle.lerp(drawn, weight)
	knees[0] = (knees[0] as Vector3).lerp(hip.lerp(drawn, 0.5) + Vector3.UP * KNEE_RISE, weight)
	joints.ankles = ankles
	joints.knees = knees
	var head: Transform3D = joints.head
	var up: Vector3 = (joints.trunk as Transform3D).basis.y.normalized()
	head.basis = Basis(up, HEAD_TURN * weight) * head.basis
	joints.head = head
