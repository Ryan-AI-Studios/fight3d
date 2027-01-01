# Reduced flash and effect quality, chosen on the first screen or over a match,
# so that whoever needs them can set them before the first blow and with any
# controller. Left and right change one, A goes round.
extends "res://ui/practice_menu.gd"

const Picture := preload("res://view/picture.gd")

const LEVELS: Array[String] = ["Low", "Medium", "High"]
# What each does and no more: no promise that the picture is safe for anyone.
# The second line of reduced flash stays until a proper test has been made.
const LINES: Dictionary = {
	"flash": "Softer and fewer bright changes, a calmer picture.\n"
			+ "Not yet tested for photosensitive epilepsy.",
	"effects": "How much is drawn of sparks, glow, hit lights and ripples.",
}
const PAUSED_HELP: String = "Left and right change the setting.  B, Start or Escape goes back."

var picture: Picture
var effects: Node


## Over a match, on which a change acts at once.
func open(game: Node) -> void:
	picture = game.picture
	effects = game.effects
	build()
	chosen.connect(_on_row)
	show_on(list, picture, "", PAUSED_HELP)


func _on_row(id: String, by: int) -> void:
	if id == "back":
		if by == 0:
			dismissed.emit()
		return
	turn(list, picture, id, by if by != 0 else 1, by == 0, effects)


## The rows, as they are now, on the given menu.
static func show_on(menu: ListMenu, now: Picture, title: String, note: String) -> void:
	var items: Array = []
	for id: String in LINES:
		items.append([id, _text(id, now), LINES[id]])
	items.append(["back", "Back"])
	menu.show_items(title, items, note)
	menu.point_at("flash")


static func _text(id: String, now: Picture) -> String:
	if id == "flash":
		return "Reduced flash: " + ("On" if now.reduced_flash else "Off")
	return "Effects: " + LEVELS[now.quality]


## One step, kept at once and put on the match if there is one; under its loading
## cover it is kept and goes on when the cover lifts. around goes from the last
## choice to the first. Any other row is left alone.
static func turn(menu: ListMenu, now: Picture, id: String, by: int, around: bool,
		on_match: Node = null) -> void:
	if id == "flash":
		var on: bool = not now.reduced_flash if around else by > 0
		if on == now.reduced_flash:
			return
		now.reduced_flash = on
		if on_match != null and not on_match.warming:
			on_match.effects.set_reduced_flash(on)
	elif id == "effects":
		var level: int = posmod(now.quality + by, LEVELS.size()) if around \
				else clampi(now.quality + by, 0, LEVELS.size() - 1)
		if level == now.quality:
			return
		now.quality = level
		if on_match != null and not on_match.warming:
			on_match.set_quality(level)
	else:
		return
	if now.folder != "":
		now.save()
	menu.set_text(id, _text(id, now))
