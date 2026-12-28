# Pictures of throws, Deflect and the rounds in the versus scene.
extends "res://tests/shot_fight.gd"


func _run() -> void:
	await process_frame
	for case: Array in [["1-toward", 0, InputWord.THROW],
			["2-toward", 1, InputWord.THROW],
			["1-away", 0, InputWord.THROW | InputWord.LEFT],
			["2-away", 1, InputWord.THROW | InputWord.RIGHT]]:
		await _throw(case[0], case[1], case[2])
	await _reset(1.5)
	_play(V)
	await _run_ticks(11)
	_play(0, InputWord.GUARD | InputWord.LEFT)
	await _run_ticks(3)
	await _save("23-deflect-up")
	for i: int in 3:
		_play(0)
		await process_frame
	await _save("24-deflected")
	for i: int in 14:
		_play(0)
		await process_frame
	await _save("25-deflected-stagger")
	await _reset(3.0)
	_play(0, InputWord.GUARD | InputWord.LEFT)
	_play(0, 0, 20)
	await _save("26-deflect-missed")
	_scene.queue_free()
	_scene = null
	await _computer()
	_scene.get_parent().free()
	await _practice()
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)


# Ticks with a drawn frame each, so that effects age as in the game.
func _run_ticks(count: int) -> void:
	for i: int in count:
		_play(0)
		await process_frame


# The reach, the grip, over the hip, the floor and lying there.
func _throw(name: String, who: int, word: int) -> void:
	await _reset(1.2)
	var words: Array = [0, 0]
	words[who] = word
	_play(words[0], words[1])
	var done: int = 0
	while _scene.session.state.fighters[who].action != "holding" and done < 60:
		_play(0)
		done += 1
	if _scene.session.state.fighters[who].action != "holding":
		_failures += 1
		print("FAIL %s: the throw never took hold" % name)
		return
	var at: int = 0
	for stage: Array in [[8, "grip"], [26, "over"], [29, "over-2"], [33, "back"], [48, "lying"]]:
		while at < int(stage[0]):
			_play(0)
			at += 1
			await process_frame
		await _save("throw-%s-%d-%s" % [name, int(stage[0]), stage[1]])


func _mode(mode: String) -> void:
	var front: Node = load("res://modes/front.tscn").instantiate()
	root.add_child(front)
	front.start(mode, "normal")
	var running: Node = front.running
	_scene = running
	running.set_physics_process(false)
	while running.effects.warming:
		await process_frame


func _computer() -> void:
	await _mode("computer")
	_scene.session.state.phase = "fight"
	_scene.session.state.wins = [0, 2]
	_scene.session.state.fighters[0].health = 0
	_play(0, 0, 40)
	await _save("27-computer-round-taken")
	_play(0, 0, 130)
	await _save("28-computer-match-won")
	_play(InputWord.JUMP)
	_play(0, 0, 20)
	await _save("29-computer-opening")


func _practice() -> void:
	await _mode("practice")
	_scene.session.state.fighters[0].x = -6000
	_scene.session.state.fighters[1].x = 6000
	_play(InputWord.THROW)
	_play(0, 0, 24)
	await _save("30-practice-throw")
	await _run_ticks(150)
	_scene.reset_positions()
	_scene.session.state.fighters[0].x = -7500
	_scene.session.state.fighters[1].x = 7500
	_play(V)
	await _run_ticks(11)
	_play(0, InputWord.GUARD | InputWord.LEFT)
	await _run_ticks(10)
	await _save("31-practice-lines")
