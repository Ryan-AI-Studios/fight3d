# Plain neutral looks for the controls screen.
extends RefCounted

const FONT_SIZE: int = 28
const BACKGROUND := Color(0.09, 0.10, 0.12)
const TEXT := Color(0.93, 0.94, 0.96)
const DIM := Color(0.62, 0.65, 0.70)
const PLAIN := Color(0.18, 0.20, 0.24)
const CHOSEN := Color(0.28, 0.36, 0.50)
const LIT := Color(0.85, 0.87, 0.92)
const CURSOR := Color(1.0, 0.82, 0.30)


static func box(fill: Color, focused: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(6)
	style.set_content_margin_all(4)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.set_border_width_all(4)
	style.border_color = CURSOR if focused else fill
	return style


static func theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = FONT_SIZE
	result.set_color("font_color", "Label", TEXT)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		result.set_color(state, "Button", TEXT)
	return result
