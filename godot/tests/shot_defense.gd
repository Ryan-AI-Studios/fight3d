# Pictures of throws, Deflect and the rounds in the versus scene.
extends "res://tests/shot_fight.gd"


func _run() -> void:
	await process_frame
	await _reset(1.2)
	_play(InputWord.THROW)
	_play(0, 0, 13)
	await _save("20-throw-about-to-land")
	_play(0, 0, 6)
	await _save("21-throw-hold")
	_play(0, 0, 14)
	await _save("22-thrown")
	await _reset(1.5)
	_play(V)
	_play(0, 0, 11)
	_play(0, InputWord.GUARD | InputWord.LEFT)
	_play(0, 0, 3)
	await _save("23-deflect-up")
	_play(0, 0, 3)
	await _save("24-deflected")
	_play(0, 0, 14)
	await _save("25-deflected-stagger")
	await _reset(3.0)
	_play(0, InputWord.GUARD | InputWord.LEFT)
	_play(0, 0, 20)
	await _save("26-deflect-missed")
	await _reset(2.0)
	_scene.session.state.wins = [2, 0]
	_scene.session.state.fighters[1].health = 0
	_play(0, 0, 40)
	await _save("27-round-taken")
	_play(0, 0, 130)
	await _save("28-match-won")
	_play(0, InputWord.JUMP)
	_play(0, 0, 20)
	await _save("29-opening")
	print("Shot failures: %d" % _failures)
	quit(1 if _failures > 0 else 0)
