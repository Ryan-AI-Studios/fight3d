# Low rolling dust for a strong blow: one layer, its clumps drawn by the shader.
extends RefCounted

const Spec := preload("res://view/effects/spec.gd")
const Layers := preload("res://view/effects/layers.gd")

## Low quality makes the dust smaller first.
const SIZES: Array[float] = [0.7, 0.85, 1.0]
## Height over width.
const LOW: float = 0.3
## Meters set back, so that a body in it stays in front.
const BEHIND: float = 0.35


## at is on the floor. away is the blow's way on screen, -1 left to 1 right.
static func roll(layers: Layers, at: Vector3, width: float, life: float, away: float,
		seed: float) -> void:
	var tall: float = width * LOW
	# Set back along the line of sight also sinks it: the camera looks down.
	layers.spawn("dust", at + Vector3(0.0, tall * 0.4 + BEHIND * 0.25, 0.0), life, 0.0,
			{"size": Vector2(width, tall), "away": away, "seed": seed, "lift": -BEHIND})
