# Draws one of everything while loading, so no shader or buffer is first used in
# the middle of a fight. The caller hides the screen while this runs.
extends RefCounted

const Look := preload("res://view/effects/look.gd")

const STEP: float = 0.03
## Long enough for the beam to charge and fire.
const STEPS: int = 36


static func run(effects: Node3D, at: Vector3) -> void:
	var was: bool = effects.get("automatic")
	effects.set("automatic", false)
	for style: int in Look.STYLE_NAMES.size():
		for kind: String in ["swing", "hit", "block", "counter", "deflect", "launch", "knockdown", "land",
				"projectile", "beam", "aura_start", "ultimate_start"]:
			effects.call("play", {"kind": kind, "style": style, "position": at, "strength": 1.0})
		for i: int in STEPS:
			effects.call("advance", STEP)
			await effects.get_tree().process_frame
		effects.call("clear")
	effects.set("automatic", was)
