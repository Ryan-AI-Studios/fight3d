# The sentences of a Lesson as this player reads them: every {action} becomes the
# button or key they have set for it, on what they hold now.
extends RefCounted

const Hub := preload("res://input/hub.gd")
const Labels := preload("res://input/labels.gd")

## Said when a step was missed three times, unless the step says it better.
const HINTS: Dictionary = {
	"far": "You were too far away. Move closer first.",
	"wrong": "That was {move}. Check the buttons above.",
	"early": "Too early. Wait until the blow is nearly there.",
	"late": "Too late. Press a little sooner.",
	"height": "Wrong height. Hold {down} with {guard} for low attacks only.",
	"guarded": "Your opponent blocked that one.",
	"running": "You were already running, so another attack came out. Stand still first, then press.",
	"running_both": "You were already running, so another attack came out. Stand still first, "
			+ "then press both at the same moment.",
}
## Of the inputs that all press one action, how many are named.
const NAMED: int = 2


## What to say for a miss: the step's own words, or else the usual ones.
static func hint(step: Dictionary, result: String) -> String:
	var own: Dictionary = step.get("hints", {})
	return own[result] if own.has(result) else HINTS.get(result, "")


## style names a controller's buttons: "xbox", "playstation" or "nintendo".
static func button(action: String, hub: Hub, layout: String, style: String) -> String:
	var bindings: Array = hub.profiles[0].layouts[layout].get(action, [])
	if bindings.is_empty():
		return "[not set]"
	var names: PackedStringArray = []
	# A direction has a stick and a pad on a controller: four names say too much.
	for binding: Array in bindings.slice(0, 1 if action in ["up", "down"] else NAMED):
		names.append("[%s]" % Labels.binding(binding, style))
	return " or ".join(names)


static func fill(text: String, hub: Hub, layout: String, style: String) -> String:
	var values: Dictionary = {}
	for action: String in hub.profiles[0].layouts[layout]:
		values[action] = button(action, hub, layout, style)
	return text.format(values)


## The layout and controller style of player 1 now; a controller before joining.
static func held_by(hub: Hub) -> Array:
	var layout: String = hub.router.layout_for(0)
	var device: int = hub.router.devices[0]
	var style: String = Labels.style_for(Input.get_joy_name(device)) if device >= 0 else "xbox"
	return [layout if layout != "" else "pad", style]
