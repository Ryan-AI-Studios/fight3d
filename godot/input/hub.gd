# Everything input needs for two players. A scene forwards events to it and
# asks for the two input words once per tick.
extends RefCounted

const Actions := preload("res://input/actions.gd")
const InputWord := preload("res://sim/input_word.gd")
const Labels := preload("res://input/labels.gd")
const Pads := preload("res://input/pads.gd")
const Profile := preload("res://input/profile.gd")
const Router := preload("res://input/router.gd")
const Sampler := preload("res://input/sampler.gd")
const Store := preload("res://input/store.gd")

var pads := Pads.new()
var sampler := Sampler.new()
var router := Router.new()
var profiles: Array[Profile] = []
var messages: PackedStringArray = []
var folder: String = "user://"
var joining: bool = false
var offers_first_screen: bool = false # the game was started from it


func _init(save_folder: String = "user://") -> void:
	folder = save_folder
	for slot: int in 2:
		var loaded: Dictionary = Store.load_profile(folder, slot)
		profiles.append(loaded["profile"] as Profile)
		if loaded["message"] != "":
			messages.append(loaded["message"])


func save(slot: int) -> bool:
	return Store.save_profile(folder, profiles[slot])


func handle(event: InputEvent) -> void:
	if not sampler.focused:
		return
	sampler.feed(event)
	if joining or router.lost.has(true) or router.can_reclaim(Sampler.device_of(event)):
		router.try_join(event, profiles)


func set_focus(value: bool) -> void:
	sampler.set_focus(value)


func connection_changed(device: int, connected: bool) -> void:
	pads.drop(device)
	if not connected:
		sampler.drop(device)
		router.disconnect_device(device)


# The word of what a joined player is holding right now, between two ticks.
func peek_buttons(slot: int) -> int:
	var layout: String = router.layout_for(slot)
	var active: Dictionary = sampler.peek(router.devices[slot])
	return Actions.word(Sampler.held(active, profiles[slot].layouts[layout]), true) & ~InputWord.DIRECTIONS


# What each player presses to jump, on what they hold now, for the help line.
func jump_keys() -> String:
	var parts: PackedStringArray = []
	for slot: int in 2:
		var layout: String = router.layout_for(slot)
		var bindings: Array = profiles[slot].layouts[layout if layout != "" else "pad"].jump
		parts.append("P%d %s" % [slot + 1,
				"none" if bindings.is_empty() else Labels.binding(bindings.back(), "xbox")])
	return ", ".join(parts)


# The two input words for this tick. A player without a device gets 0.
# toward_right says, per player, which way their opponent is on screen.
func sample(toward_right: Array[bool] = [true, false]) -> Array[int]:
	var frame: Dictionary = sampler.read_tick()
	var words: Array[int] = [0, 0]
	for slot: int in 2:
		var layout: String = router.layout_for(slot)
		if layout == "" or not frame.has(router.devices[slot]):
			continue
		var held: Dictionary = Sampler.held(frame[router.devices[slot]], profiles[slot].layouts[layout])
		words[slot] = Actions.word(held, toward_right[slot])
	return words
