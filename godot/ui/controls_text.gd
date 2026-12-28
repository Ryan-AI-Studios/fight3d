# The words on the controls screen that depend on the controller in hand.
extends RefCounted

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
