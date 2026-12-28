# The words on the controls screen that depend on the controller in hand.
extends RefCounted

const Hub := preload("res://input/hub.gd")
## As many as the pause screen names.
const SHARE_KEYS: int = 4
const Codes := preload("res://input/codes.gd")
const Labels := preload("res://input/labels.gd")
const MenuInput := preload("res://ui/menu_input.gd")


static func pad_name(button: int, style: String) -> String:
	return Labels.text(Codes.button(button), style)


static func hint(style: String) -> String:
	return "Move with the D-pad, stick or arrows. %s or Enter chooses. %s or Backspace goes back." \
			% [pad_name(MenuInput.accept_button(style), style),
					pad_name(MenuInput.back_button(style), style)]


## What leaves a capture: Start on a controller list, Escape on a keyboard one.
static func cancel_key(layout: String, style: String) -> String:
	return pad_name(JOY_BUTTON_START, style) if layout == "pad" else "Escape"


## What is said when a controller goes. Enter may be the other player's, so
## beside a keyboard player the keys that share it are named instead.
static func lost(hub: Hub, slot: int) -> String:
	var keys: String = "Enter for the keyboard"
	if hub.router.devices.has(hub.router.KEYBOARD):
		var names: PackedStringArray = []
		for code: Key in hub.router.share_keys(hub.profiles).slice(0, SHARE_KEYS):
			names.append(Labels.text(Codes.key(code), "xbox"))
		# A keyboard player's own keys can leave none over to share it with.
		if names.is_empty():
			return "Player %d's controller disconnected. Press a button on it." % (slot + 1)
		keys = "one of %s to share the keyboard" % ", ".join(names)
	return "Player %d's controller disconnected. Press a button on it, or %s." % [slot + 1, keys]
