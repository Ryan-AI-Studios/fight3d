# What each fighter's Energy looks and sounds like, by name. A fighter's Final
# Stroke can be added to the same table.
extends RefCounted

const UltimateScene := preload("res://view/energy/ultimate_scene.gd")
const UltimateShow := preload("res://view/energy/ultimate_show.gd")
const MountainScene := preload("res://view/energy/mountain_scene.gd")
const MountainShow := preload("res://view/energy/mountain_show.gd")
const StaffThrown := preload("res://view/energy/staff_thrown.gd")

## scene: static bodies() and camera() of the Ultimate, as ultimate_scene.gd has
## them. show: the node that lights it. thrown: the node that draws the
## projectile and the beam, or null for the open hand's wind and beam of
## energy_show.gd. sounds: [tick of the scene, name].
const TABLE: Dictionary = {
	"Itsuki": {"scene": UltimateScene, "show": UltimateShow, "thrown": null,
		"sounds": [[0, "storm_open"], [UltimateScene.SIDE, "storm_draw"],
			[UltimateScene.DASH, "storm_cuts"], [UltimateScene.SHEATHE + 8, "storm_sheathe"],
			[UltimateScene.CLICK, "storm_click"], [UltimateScene.CLICK + 3, "storm_burst"]]},
	"Shihou": {"scene": MountainScene, "show": MountainShow, "thrown": StaffThrown,
		"sounds": [[0, "mountain_open"], [MountainScene.GROW, "mountain_grow"],
			[MountainScene.DROP, "mountain_drop"], [MountainScene.LAND, "mountain_land"],
			[MountainScene.YAWN, "mountain_yawn"]]},
}


## {} for a fighter the table does not name.
static func of(who: int, rules: Dictionary) -> Dictionary:
	return TABLE.get(rules.fighters[who].name, {})


## The look of the Ultimate whose scene is playing, or {}.
static func playing(state: Dictionary, rules: Dictionary) -> Dictionary:
	var who: int = UltimateScene.striker(state)
	return {} if who < 0 else of(int(state.fighters[who].who), rules)
