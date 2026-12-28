# The arena's light and colors as data, so that directions can be laid side by
# side. To be cut down to the one the owner picks.
extends RefCounted

## Set before an arena is built.
static var picked: String = "mist"

const LOOKS: Dictionary = {
	# As before the three lights, for comparison.
	"main": {
		"sun_color": Color(1.0, 0.96, 0.9), "sun_energy": 1.0, "sun_blur": 1.0,
		"sun_turn": Vector2(-0.75, 0.55),
		"fill_color": Color(0.86, 0.9, 1.0), "fill_least": 0.15, "fill_most": 1.1,
		"back_color": Color.WHITE, "back_energy": 0.0, "back_asides": [1.0],
		"ambient_color": Color(0.56, 0.6, 0.72), "ambient_energy": 0.7,
		"floor_center": Vector3.ONE, "floor_edge": Vector3.ONE, "floor_spots": 0.0,
		"sky_light": 1.0, "mist_color": Vector3.ZERO, "mist": 0.0,
	},
	# Pale mist behind a warm pool of floor: dark stands off light.
	"mist": {
		"sun_color": Color(1.0, 0.96, 0.92), "sun_energy": 1.5, "sun_blur": 2.0,
		"sun_turn": Vector2(-0.65, 0.7),
		"fill_color": Color(0.92, 0.95, 1.0), "fill_least": 0.06, "fill_most": 0.5,
		"back_color": Color(1.0, 0.95, 0.88), "back_energy": 0.6, "back_asides": [0.6],
		"ambient_color": Color(0.6, 0.6, 0.62), "ambient_energy": 0.35,
		"floor_center": Vector3(2.6, 2.5, 2.35), "floor_edge": Vector3(0.5, 0.5, 0.52),
		"floor_spots": 0.6,
		"sky_light": 0.72, "mist_color": Vector3(0.24, 0.31, 0.40), "mist": 0.9,
	},
	# Dark court and sky, and the outline drawn by light from behind.
	"sun": {
		"sun_color": Color(1.0, 0.95, 0.89), "sun_energy": 1.45, "sun_blur": 2.0,
		"sun_turn": Vector2(-0.5, 1.15),
		"fill_color": Color(0.92, 0.95, 1.0), "fill_least": 0.06, "fill_most": 0.5,
		"back_color": Color(1.0, 0.91, 0.78), "back_energy": 2.4, "back_asides": [0.4, -0.4],
		"ambient_color": Color(0.6, 0.6, 0.62), "ambient_energy": 0.35,
		"floor_center": Vector3(0.7, 0.74, 0.85), "floor_edge": Vector3(0.36, 0.39, 0.46),
		"floor_spots": 0.6,
		"sky_light": 0.6, "mist_color": Vector3.ZERO, "mist": 0.0,
	},
}


static func now() -> Dictionary:
	return LOOKS[picked]
