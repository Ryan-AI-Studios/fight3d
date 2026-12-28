# The Final Stroke's input, small at the bottom on the winner's side, in that
# player's own button names: Down, then toward and Energy. Down stays lit while
# it still counts, and the bar drains once the winner can move.
extends CanvasLayer

const Rounds := preload("res://sim/rounds.gd")
const Intent := preload("res://sim/intent.gd")
const Words := preload("res://modes/lessons/words.gd")
const Labels := preload("res://input/labels.gd")
const Hub := preload("res://input/hub.gd")

const WIDTH: float = 520.0
const EDGE: float = 60.0
const LIT := Color(1.0, 0.86, 0.4)
const PLAIN := Color(0.93, 0.94, 0.96)

var _box := Control.new()
var _down: Label
var _rest: Label
var _bar := ColorRect.new()


func _init() -> void:
	add_child(_box)
	var row := HBoxContainer.new()
	row.size = Vector2(WIDTH, 50.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_box.add_child(row)
	_down = _label(row, 34)
	_label(row, 24).text = "then"
	_rest = _label(row, 34)
	var under := ColorRect.new()
	under.color = Color(0.0, 0.0, 0.0, 0.5)
	under.position = Vector2(60.0, 56.0)
	under.size = Vector2(WIDTH - 120.0, 8.0)
	_box.add_child(under)
	_bar.color = PLAIN
	_bar.position = under.position
	_bar.size = under.size
	_box.add_child(_bar)
	visible = false


func _label(parent: Control, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	parent.add_child(label)
	return label


## human says which players are people: the computer is shown nothing.
func show_for(state: Dictionary, rules: Dictionary, hub: Hub, human: Array[bool]) -> void:
	var by: int = state.final_by
	visible = state.phase == Rounds.FINISH and by >= 0 and int(state.scene_left) == 0 \
			and int(state.final_left) > 0 and human[by]
	if not visible:
		return
	var mine: Dictionary = state.fighters[by]
	var size: Vector2 = _box.get_viewport_rect().size
	_box.position = Vector2(EDGE if by == 0 else size.x - EDGE - WIDTH, size.y - 110.0)
	var layout: String = hub.router.layout_for(by)
	var device: int = hub.router.devices[by]
	var bindings: Array = hub.profiles[by].layouts[layout if layout != "" else "pad"].energy
	var style: String = Labels.style_for(Input.get_joy_name(device)) if device >= 0 else "xbox"
	var button: String = "not set" if bindings.is_empty() else Labels.binding(bindings[0], style)
	var right: bool = Intent.side_of(mine, state.fighters[1 - by], state.view) > 0
	_down.text = "Down"
	_rest.text = "%s + [%s]" % ["→" if right else "←", button]
	# Down counts on the next tick if it was last held this recently.
	var held: bool = int(state.tick) + 1 - int(mine.down_at) <= int(rules.combat.final_down_ticks)
	_down.add_theme_color_override("font_color", LIT if held else PLAIN)
	_bar.size.x = (WIDTH - 120.0) * float(state.final_left) / float(rules.combat.final_offer_ticks)


func down_lit() -> bool:
	return _down.get_theme_color("font_color") == LIT


func input_text() -> String:
	return "%s then %s" % [_down.text, _rest.text]


func bar_width() -> float:
	return _bar.size.x
