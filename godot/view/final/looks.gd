# Each fighter's Final Stroke, by name: the one place that says whose is which.
extends RefCounted

const LineScene := preload("res://view/final/final_scene.gd")
const LineShow := preload("res://view/final/line_show.gd")
const MoonScene := preload("res://view/final/moon_scene.gd")
const MoonShow := preload("res://view/final/moon_show.gd")

## scene: static bodies(), camera() and at_ease(), GONE and SOUNDS, as
## final_scene.gd has them. show: the node that draws what is not a body.
const TABLE: Dictionary = {
	"Itsuki": {"scene": LineScene, "show": LineShow},
	"Shihou": {"scene": MoonScene, "show": MoonShow},
}


## The look of this player's fighter.
static func of(state: Dictionary, rules: Dictionary, player: int) -> Dictionary:
	return TABLE[rules.fighters[state.fighters[player].who].name]
