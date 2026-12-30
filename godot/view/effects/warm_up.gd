# Draws one of everything while loading, so no shader or buffer is first used in
# the middle of a fight. The caller hides the screen while this runs.
extends RefCounted

const Look := preload("res://view/effects/look.gd")
const Dust := preload("res://view/effects/dust.gd")

const STEP: float = 0.03
## Long enough for the beam to charge and fire.
const STEPS: int = 36


## False once the effects were freed or taken out of the scene.
static func _here(effects: Variant) -> bool:
	return is_instance_valid(effects) and (effects as Node).is_inside_tree()


static func run(effects: Variant, at: Vector3) -> void:
	var was: bool = effects.get("automatic")
	effects.set("automatic", false)
	for style: int in Look.STYLE_NAMES.size():
		if not _here(effects):
			break
		for kind: String in ["swing", "hit", "block", "counter", "deflect", "launch", "knockdown", "land", "grow",
				"projectile", "beam", "pierced", "clash", "aura_start", "ultimate_start"]:
			effects.call("play", {"kind": kind, "style": style, "position": at, "strength": 1.0})
		# The dust behind a struck man's feet needs one standing, which no event
		# here has; drawn by itself it gives no later burst another shape.
		Dust.roll(effects.get("layers"), at, 1.0, 0.5, 0.0, 0.0)
		for i: int in STEPS:
			effects.call("advance", STEP)
			await (effects as Node).get_tree().process_frame
			if not _here(effects):
				break
		if is_instance_valid(effects):
			effects.call("clear")
	if is_instance_valid(effects):
		effects.set("automatic", was)
