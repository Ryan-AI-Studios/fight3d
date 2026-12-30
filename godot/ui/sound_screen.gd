# The two volumes, over a match. Left and right change one, and a blow is played
# so that the change is heard.
extends "res://ui/practice_menu.gd"

const Volume := preload("res://view/sound/volume.gd")
const SoundPlayer := preload("res://view/sound/sound_player.gd")

var folder: String = "user://"
var volume: Dictionary
var sample: SoundPlayer


func open(save_folder: String) -> void:
	folder = save_folder
	build()
	volume = Volume.read(folder)
	sample = SoundPlayer.new()
	add_child(sample)
	chosen.connect(_on_row)
	_show()


func _show() -> void:
	var items: Array = []
	for name: String in Volume.NAMES:
		items.append([name, Volume.text(name, volume)])
	items.append(["back", "Back"])
	list.show_items("", items, "Left and right change the setting.  B, Start or Escape goes back.")


func _on_row(id: String, by: int) -> void:
	if id == "back":
		if by == 0:
			dismissed.emit()
		return
	if not Volume.turn(volume, id, by if by != 0 else 1, by == 0):
		return
	Volume.apply(volume)
	Volume.save(folder, volume)
	_show()
	sample.play("hit_light", 1, get_viewport().get_visible_rect().size * 0.5)
