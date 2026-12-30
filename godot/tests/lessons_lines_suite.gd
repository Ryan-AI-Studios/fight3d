# No task runs over two lines under the fighters, and nothing said below it over
# one, whatever the buttons are called: the picture is framed above that.
extends RefCounted

const Check := preload("res://tests/check.gd")
const Books := preload("res://modes/lessons/books.gd")
const Words := preload("res://modes/lessons/words.gd")
const Presets := preload("res://input/presets.gd")
const Hub := preload("res://input/hub.gd")
const LessonPanel := preload("res://ui/lesson_panel.gd")
const Shihou := preload("res://tests/lessons_shihou_suite.gd")


func run(t: Check) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var panel := LessonPanel.new()
	tree.root.add_child(panel)
	panel.build()
	var hub := Hub.new("user://lessons_shihou")
	var texts: Dictionary = {}
	var said: Dictionary = {}
	for pupil: String in Books.PUPILS:
		for preset: String in Presets.NAMES:
			hub.profiles[0].use_preset(preset)
			for layout: String in Presets.LAYOUTS:
				for style: String in Shihou.STYLES:
					for step: Dictionary in Shihou._steps(pupil):
						var filled: String = Words.fill(step.text, hub, layout, style)
						texts[filled] = "%s %s" % [pupil, step.id]
						var after: Array = step.get("hints", {}).values() + Words.HINTS.values()
						after.append("Step done!  " + step.get("praise", ""))
						for line: String in after:
							var move: String = String(step.goal.get("move", "Straight Cut"))
							said[Words.fill(line, hub, layout, style).replace("{move}", move)] = step.id
	for text: String in texts:
		panel.task.text = text
		await tree.process_frame
		var lines: int = panel.task.get_line_count()
		t.ok(lines <= 2, "%s takes %d lines: %s" % [texts[text], lines, text])
	# The picture is framed above one line of these.
	for text: String in said:
		panel.say.text = text
		await tree.process_frame
		var lines: int = panel.say.get_line_count()
		t.ok(lines <= 1, "%s says %d lines: %s" % [said[text], lines, text])
	tree.root.remove_child(panel)
	panel.queue_free()
